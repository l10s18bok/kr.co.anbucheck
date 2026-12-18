package kr.co.anbucheck.live

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import com.google.firebase.messaging.NotificationResponse
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * FCM **AndroidConfigV2 `RemoteNotification` + `mutable_content`** 수신 — 서버 정각 트리거로
 * 앱 실행 없이 안부를 보낸다(iOS Notification Service Extension과 같은 구조).
 *
 * 설계: `.ref/Android-FCM-v2-정시트리거-체크리스트.md` §0. 0-1 스파이크에서 이 콜백이 실제로
 * 불리고 처리 예산이 약 20초임을 확인했다(2026-11-28, 에뮬레이터).
 *
 * | 결과 | 알림 |
 * |---|---|
 * | 보냄 / 이미 보냄 | 조용한 영수증(`anbu_receipt`, 저중요도) — 숨기지 않는다(D3) |
 * | 전송 실패 | 서버가 보낸 원본("안부 확인이 필요합니다")을 **즉시** 게시(D4) — 미전송 칸(`anbu_safety_net`+ID 0) |
 * | 대상자 아님 / 어제 트리거 | `suppress()` — 사실이 아닌 경고를 띄우지 않는다(D4b) |
 *
 * ⚠️ `super.onNotificationReceived()`를 부르지 말 것 — SDK 기본 구현이 `UnimplementedException`을
 * 던져 v1 broadcast 경로로 되돌아간다. 이 메서드에서 예외가 나면 GMS가 원본을 대신 띄운다.
 *
 * v1 메시지(보호자 알림 등)는 이 메서드를 거치지 않고 상속된 `onMessageReceived`로 Flutter에 간다.
 */
class AnbuMessagingService : FlutterFirebaseMessagingService() {

    override fun onNotificationReceived(message: RemoteMessage): NotificationResponse {
        val enteredAt = SystemClock.elapsedRealtime()
        val sdkDeadline = message.elapsedRealtimeProcessingDeadlineMs
        val deadline = if (sdkDeadline > enteredAt) sdkDeadline else enteredAt + DEFAULT_BUDGET_MS
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val n = message.notification
        val type = message.data["type"]

        Log.i(
            TAG,
            "V2 RECEIVED type=$type priority=${message.priority} original=${message.originalPriority} " +
                "budgetMs=${deadline - enteredAt} idle=${pm.isDeviceIdleMode} interactive=${pm.isInteractive} " +
                "sentTime=${message.sentTime} tag=${n?.tag} dataKeys=${message.data.keys}",
        )

        if (type == SelfCareOkNotice.TYPE) {
            // 나를 위한 안부 — 매일 묻는 알림. 시스템이 그리는 v1 알림에는 버튼을 달 수 없어 v2로 받는다.
            return NotificationResponse.create(SAFETY_NET_TAG, 0, SelfCareOkNotice.ask(this, n?.title, n?.body))
        }
        if (type != TYPE_TRIGGER) {
            // 다른 v2 타입이 생기면 서버가 보낸 그대로 보여준다.
            return NotificationResponse.create(n?.tag, 0, original(n))
        }

        // ② 앱 자체 복귀의 입력 — "v2가 이 기기에 오고 있다". 전송 결과와 무관하게 콜백이 불린 날을 남긴다
        // (서버 ③ 자동 제외도 이 값을 다음 안부의 `v2_received`로 받는다). 실패해도 전송은 계속한다.
        try {
            V2State.markReceived(getSharedPreferences(V2State.PREFS, Context.MODE_PRIVATE), java.time.LocalDate.now())
        } catch (_: Throwable) {}

        val v2Meta = org.json.JSONObject().apply {
            put("v2_budget_ms", deadline - enteredAt)
            put("v2_prio", message.priority)
            put("v2_prio_orig", message.originalPriority)
        }
        val outcome = try {
            V2HeartbeatSender(this).handle(message.data, deadline, v2Meta)
        } catch (e: Exception) {
            Log.e(TAG, "sender 예외", e)
            V2HeartbeatSender.Outcome.FAILED
        }

        val response = when (outcome) {
            V2HeartbeatSender.Outcome.SENT, V2HeartbeatSender.Outcome.ALREADY_SENT -> {
                clearStaleAlerts()
                NotificationResponse.create(RECEIPT_TAG, 0, receiptOrPaused())
            }
            // ⚠️ 실패 알림은 **미전송 칸**(태그 `anbu_safety_net` + ID 0)에 게시한다 — 서버 +60분·+2h 미전송
            // 푸시(FCM이 같은 태그로 ID 0에 게시)와 Dart "전송 실패" 알림(`notifySendFailed`)도 이 칸이라
            // 무엇이 먼저 뜨든 서로 덮어써 **미전송 알림은 하나만** 남는다(2026-12-08). 칸을 나누면 같은 뜻의
            // 알림이 2개 쌓인다(2026-11-28 v2↔워커, 12-08 전송 실패↔+60분 푸시). 성공하면 [clearStaleAlerts]·
            // Dart `cancelSubjectSafetyNet`이 이 태그를 지운다.
            V2HeartbeatSender.Outcome.FAILED -> NotificationResponse.create(SAFETY_NET_TAG, 0, original(n))
            V2HeartbeatSender.Outcome.SKIP_NOT_SUBJECT, V2HeartbeatSender.Outcome.SKIP_STALE,
            V2HeartbeatSender.Outcome.SKIP_EARLY ->
                NotificationResponse.suppress()
        }
        Log.i(TAG, "V2 RESPONDED outcome=$outcome elapsedMs=${SystemClock.elapsedRealtime() - enteredAt}")
        return response
    }

    /** 서버가 보낸 원본 문구 그대로(실패 시). 태그는 서버 값(`anbu_safety_net`). */
    private fun original(n: RemoteMessage.Notification?): Notification {
        val channelId = n?.channelId ?: ALERT_CHANNEL_ID
        ensureChannel(channelId, NotificationManager.IMPORTANCE_HIGH, cached("noti_channel_name", "Anbu"))
        val body = n?.body ?: ""
        return Notification.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(n?.title ?: "")
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(launchIntent())
            .build()
    }

    /**
     * 조용한 영수증 — iOS 확장의 "✅ 안부 전달 완료"와 같은 문구(`NotificationTextCache` 캐시).
     * ⚠️ 태그를 `anbu_safety_net`으로 바꾸지 말 것 — Dart `cancelSubjectSafetyNet()`과 +2h 푸시가
     * 그 태그를 지우거나 덮는다(D3).
     */
    private fun receipt(): Notification {
        val title = cached("nse_delivered_title", "✅ Anbu")
        val delivered = cached("nse_delivered_body", "")
        // [📍 위치 전달하기] 버튼(2026-12-11, Dart 영수증과 같은 규칙) — 버튼 글자와 안내 본문이 **둘 다
        // 캐시돼 있을 때만** 단다. 본문 탭은 앱만 열고(위치 없음), 버튼만 위치를 바로 보낸다.
        // 캐시가 비면(업데이트 후 앱을 아직 안 연 기기) 버튼 없이 옛 본문 + 일반 탭(= 물어본 뒤 보내기).
        // ⚠️ 옛 키 `nse_delivered_location_hint`를 읽지 말 것 — 1.3.9+79 캐시가 남아 "탭하면 보낸다"는 거짓 문구가 뜬다.
        // ⚠️ 버튼 글자에 굵게·크게 서식을 넣지 않는다 — Dart 영수증(플러그인)이 못 넣어, 날마다 모양이 달라진다.
        val action = cached("nse_delivered_action", "")
        val hint = cached("nse_delivered_action_hint_android", "")
        val withButton = action.isNotEmpty() && hint.isNotEmpty()
        val body = if (withButton) hint else delivered
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val intent = if (!withButton) launchIntent()
            else launchIntent(TAP_TYPE_RECEIPT_PREFIX + today, TAP_REQUEST_CODE_RECEIPT)
        // 채널 이름은 설정 화면에 보인다 — 영수증 제목을 그대로 쓴다(별도 번역 키 없이 20개 언어).
        ensureChannel(RECEIPT_CHANNEL_ID, NotificationManager.IMPORTANCE_LOW, title)
        val builder = Notification.Builder(this, RECEIPT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body)) // 긴 언어에서도 안내 문장이 잘리지 않게
            // 탭해도 지우지 않는다(2026-12-11) — 사용자가 직접 밀어 지우기 전까지 남아 [📍 위치 전달하기]를
            // 언제든 다시 누를 수 있어야 한다. 칸이 하나라 다음 날 것이 덮어써 쌓이지 않는다.
            .setAutoCancel(false)
            .setContentIntent(intent)
        if (withButton) {
            // ⚠️ requestCode를 본문 PendingIntent와 다르게 — 같으면 FLAG_UPDATE_CURRENT가 extra를 덮어써
            // 본문 탭도 위치를 보낸다. 버튼을 눌러도 알림은 남는다(공유 뒤에도 지우지 않는다 — 다시 보낼 수 있게).
            launchIntent(TAP_TYPE_RECEIPT_SHARE_PREFIX + today, TAP_REQUEST_CODE_RECEIPT_SHARE)?.let {
                builder.addAction(Notification.Action.Builder(null, action, it).build())
            }
        }
        return builder.build()
    }

    /**
     * 구독이 끝나 안부 보내기가 멈췄으면(마지막 안부 응답 `blocked`, `flutter.hb_send_blocked`) 영수증 대신 멈춤 안내.
     * 같은 칸(태그 `anbu_receipt`·ID 0·채널 `anbu_quiet`)이라 Dart `_showPausedNotice`와 하나만 남는다. 위치 버튼 없음,
     * 탭하면 구독 화면(`subscription_expired`). 문구 캐시가 비면 영수증을 그대로 띄운다(업데이트 뒤 앱을 아직 안 연 기기).
     */
    private fun receiptOrPaused(): Notification {
        val blocked = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getBoolean("flutter.hb_send_blocked", false)
        val title = cached("nse_paused_title", "")
        val body = cached("nse_paused_body", "")
        if (!blocked || title.isEmpty() || body.isEmpty()) return receipt()
        // 채널 이름은 영수증과 같게 — 이미 만들어졌으면 그대로다.
        ensureChannel(RECEIPT_CHANNEL_ID, NotificationManager.IMPORTANCE_LOW, cached("nse_delivered_title", "✅ Anbu"))
        return Notification.Builder(this, RECEIPT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(launchIntent(TAP_TYPE_PAUSED, TAP_REQUEST_CODE_PAUSED))
            .build()
    }

    /** D7: 앞서 뜬 실패 알림·서버 안전망 알림 정리(Dart `_onHeartbeatSent`가 하던 일). */
    private fun clearStaleAlerts() {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        try {
            nm.cancel(LEGACY_SEND_FAILED_ID) // 업데이트 전에 떠 있던 옛 전송 실패 칸
            nm.activeNotifications.filter { it.tag == SAFETY_NET_TAG }.forEach { nm.cancel(it.tag, it.id) }
        } catch (e: Exception) {
            Log.w(TAG, "알림 정리 실패: ${e.javaClass.simpleName}")
        }
    }

    private fun ensureChannel(id: String, importance: Int, name: String) {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        if (nm.getNotificationChannel(id) != null) return
        nm.createNotificationChannel(NotificationChannel(id, name, importance).apply {
            if (importance <= NotificationManager.IMPORTANCE_LOW) {
                setSound(null, null)
                enableVibration(false)
            }
        })
    }

    private fun cached(key: String, fallback: String): String =
        getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.noti_text_$key", null) ?: fallback

    /**
     * 탭 → 앱을 열고 Dart에 `subject_safety_net` 탭으로 전달한다([MainActivity.EXTRA_TAP_TYPE]). 영수증은
     * [TAP_TYPE_RECEIPT_PREFIX]+날짜로 보내 위치 공유까지 이어진다.
     * 그 타입은 이미 모든 경로가 처리한다 — safety_home 이동, 미전송이면 재전송, 안내 다이얼로그
     * ("이미 @time에 전달됨" / "방금 전달됨"), Splash 버전 체크 생략. 영수증을 탭해도 같은 경로라
     * "이미 전달됨"이 정확히 안내된다.
     */
    private fun launchIntent(
        tapType: String = TAP_TYPE,
        requestCode: Int = TAP_REQUEST_CODE,
    ): PendingIntent? {
        val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        intent.putExtra(MainActivity.EXTRA_TAP_TYPE, tapType)
        return PendingIntent.getActivity(
            this, requestCode, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    companion object {
        private const val TAG = "AnbuFcmV2"
        private const val TYPE_TRIGGER = "heartbeat_push_v2"
        private const val ALERT_CHANNEL_ID = "anbu_alerts"
        private const val RECEIPT_CHANNEL_ID = "anbu_quiet"
        private const val RECEIPT_TAG = "anbu_receipt"
        private const val SAFETY_NET_TAG = "anbu_safety_net"
        /** 옛 전송 실패 칸(Dart `LocalAlarmService._legacySendFailedId`) — 업데이트 전 알림 정리용. */
        private const val LEGACY_SEND_FAILED_ID = 0x53466169
        private const val DEFAULT_BUDGET_MS = 20_000L
        private const val TAP_TYPE = "subject_safety_net"
        private const val TAP_REQUEST_CODE = 0x41763254 // 'Av2T' — 다른 PendingIntent와 겹치지 않게
        /** 멈춤 안내 탭 — Dart가 구독 만료 알림 탭과 같게 구독 화면으로 연다(`fcm_service` `subscription_expired`). */
        private const val TAP_TYPE_PAUSED = "subscription_expired"
        private const val TAP_REQUEST_CODE_PAUSED = 0x41763250 // 'Av2P'
        /**
         * 영수증 본문 탭(`receipt_<yyyy-MM-dd>`) — Dart가 "전달 완료 알림"으로 알아보고 앱만 연다(위치 없음).
         * 위치는 [TAP_TYPE_RECEIPT_SHARE_PREFIX] 버튼일 때만 바로 보낸다(`LocationShareService`, 2026-12-11).
         * Dart 진입점이 `subject_safety_net`으로 바꿔 기존 경로(안부 홈·이미 전달됨 안내)도 그대로 탄다.
         * request code를 따로 두는 이유: 같은 code + FLAG_UPDATE_CURRENT면 실패 알림의 PendingIntent extra를 덮는다.
         */
        private const val TAP_TYPE_RECEIPT_PREFIX = "receipt_"
        private const val TAP_REQUEST_CODE_RECEIPT = 0x41763252 // 'Av2R'
        /** 영수증 [📍 위치 전달하기] 버튼 탭 타입 — Dart `LocalAlarmService.receiptSharePrefix`와 같아야 한다. */
        private const val TAP_TYPE_RECEIPT_SHARE_PREFIX = "receipt_share_"
        private const val TAP_REQUEST_CODE_RECEIPT_SHARE = 0x41763253 // 'Av2S'
    }
}
