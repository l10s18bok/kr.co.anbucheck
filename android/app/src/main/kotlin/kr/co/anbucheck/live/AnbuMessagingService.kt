package kr.co.anbucheck.live

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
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
 * | 전송 실패 | 서버가 보낸 원본("안부를 아직 전하지 못했습니다")을 **즉시** 게시(D4) — Dart "전송 실패" 알림과 같은 칸 |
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
                NotificationResponse.create(RECEIPT_TAG, 0, receipt())
            }
            // ⚠️ 실패 알림은 Dart "전송 실패" 알림과 **같은 칸**(tag 없음 + ID SEND_FAILED_ID)에 게시한다.
            // 다른 칸(tag `anbu_safety_net`)에 두면 뒤이어 알람·워커도 실패했을 때 같은 뜻의 알림이
            // 두 개 쌓였다(2026-11-28 에뮬레이터 실측). 같은 칸이면 Dart `notifySendFailed`가 조용히
            // 덮어쓰고(onlyAlertOnce), 어느 경로가 성공하든 `cancelSendFailed`·[clearStaleAlerts]가 지운다.
            V2HeartbeatSender.Outcome.FAILED -> NotificationResponse.create(null, SEND_FAILED_ID, original(n))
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
        val body = cached("nse_delivered_body", "")
        // 채널 이름은 설정 화면에 보인다 — 영수증 제목을 그대로 쓴다(별도 번역 키 없이 20개 언어).
        ensureChannel(RECEIPT_CHANNEL_ID, NotificationManager.IMPORTANCE_LOW, title)
        return Notification.Builder(this, RECEIPT_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(launchIntent())
            .build()
    }

    /** D7: 앞서 뜬 실패 알림·서버 안전망 알림 정리(Dart `_onHeartbeatSent`가 하던 일). */
    private fun clearStaleAlerts() {
        val nm = getSystemService(NotificationManager::class.java) ?: return
        try {
            nm.cancel(SEND_FAILED_ID)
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
     * 탭 → 앱을 열고 Dart에 `subject_safety_net` 탭으로 전달한다([MainActivity.EXTRA_TAP_TYPE]).
     * 그 타입은 이미 모든 경로가 처리한다 — safety_home 이동, 미전송이면 재전송, 안내 다이얼로그
     * ("이미 @time에 전달됨" / "방금 전달됨"), Splash 버전 체크 생략. 영수증을 탭해도 같은 경로라
     * "이미 전달됨"이 정확히 안내된다.
     */
    private fun launchIntent(): PendingIntent? {
        val intent = packageManager.getLaunchIntentForPackage(packageName) ?: return null
        intent.putExtra(MainActivity.EXTRA_TAP_TYPE, TAP_TYPE)
        return PendingIntent.getActivity(
            this, TAP_REQUEST_CODE, intent,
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
        /** Dart `LocalAlarmService._sendFailedId` (0x53466169)와 같아야 한다. */
        private const val SEND_FAILED_ID = 0x53466169
        private const val DEFAULT_BUDGET_MS = 20_000L
        private const val TAP_TYPE = "subject_safety_net"
        private const val TAP_REQUEST_CODE = 0x41763254 // 'Av2T' — 다른 PendingIntent와 겹치지 않게
    }
}
