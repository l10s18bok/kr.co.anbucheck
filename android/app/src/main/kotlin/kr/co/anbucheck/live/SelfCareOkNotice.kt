package kr.co.anbucheck.live

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * "나를 위한 안부"의 매일 묻는 알림과 그 결과 알림. 버튼 처리는 [SelfCareOkReceiver].
 *
 * 서버는 제목과 본문만 보낸다. [괜찮아요] 버튼과 "버튼이 안 보이면 …" 안내는 여기서 붙인다.
 *
 * ⚠️ 모두 **미전송 칸**(태그 `anbu_safety_net` + ID 0) 하나에 띄운다 — 같은 뜻의 알림이 2개 쌓이지 않는다.
 * 안부가 전송되면 기존 정리 경로(Dart `cancelSubjectSafetyNet`)가 이 칸도 함께 지운다.
 */
object SelfCareOkNotice {
    /** 서버 `data.type`이자 본문 탭을 Dart로 넘길 타입. */
    const val TYPE = "self_care_check"
    const val TAG = "anbu_safety_net"
    const val ID = 0

    const val EXTRA_TITLE = "title"
    const val EXTRA_BODY = "body"

    private const val CHANNEL_ID = "anbu_alerts"
    private const val REQUEST_OPEN = 0x41763243   // 'Av2C' — 본문 탭
    private const val REQUEST_BUTTON = 0x4176324F // 'Av2O' — [괜찮아요]
    private const val REQUEST_DONE = 0x41763244   // 'Av2D' — 결과 알림 탭

    /** 매일 묻는 알림. 안내는 접힌 상태에서도 보이게 **맨 앞**에 둔다. */
    fun ask(context: Context, title: String?, body: String?): Notification {
        val text = body ?: ""
        val hint = text(context, "self_care_ok_hint_android")
        // 버튼 글자와 안내가 둘 다 있을 때만 붙인다 — 없는 버튼을 안내하거나, 안내 없이 버튼만 숨어 있지 않게.
        val withButton = text(context, "self_care_ok_action").isNotEmpty() && hint.isNotEmpty()
        val builder = builder(context, title ?: "", if (withButton) "$hint\n$text" else text)
            .setContentIntent(open(context, TYPE, REQUEST_OPEN))
        if (withButton) builder.addAction(button(context, title ?: "", text))
        return builder.build()
    }

    /** 누른 뒤 서버 답을 기다리는 동안 — 눌린 것이 보이도록 막대만 움직인다. */
    fun sending(context: Context, title: String, body: String): Notification =
        builder(context, title, body).setProgress(0, 0, true).setContentIntent(open(context, TYPE, REQUEST_OPEN)).build()

    /** 서버가 받은 뒤에만 띄운다. 눌러도 앱만 열린다(다시 확인을 보내지 않는다). */
    fun done(context: Context, message: String?): Notification =
        builder(
            context,
            text(context, "self_care_ok_done_title", "✅"),
            message?.takeIf { it.isNotBlank() } ?: text(context, "self_care_ok_done_body"),
        ).setContentIntent(open(context, null, REQUEST_DONE)).build()

    /** 전하지 못했다 — 버튼을 남겨 다시 누를 수 있게 한다. */
    fun failed(context: Context, title: String, body: String): Notification =
        builder(
            context,
            text(context, "self_care_ok_failed_title", title),
            text(context, "self_care_ok_failed_body", body),
        ).setContentIntent(open(context, TYPE, REQUEST_OPEN)).addAction(button(context, title, body)).build()

    fun post(context: Context, notification: Notification) {
        context.getSystemService(NotificationManager::class.java)?.notify(TAG, ID, notification)
    }

    /** 앱이 저장해 둔 번역 문구(`NotificationTextCache`). */
    fun text(context: Context, key: String, fallback: String = ""): String =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.noti_text_$key", null) ?: fallback

    private fun builder(context: Context, title: String, body: String): Notification.Builder {
        val nm = context.getSystemService(NotificationManager::class.java)
        if (nm != null && nm.getNotificationChannel(CHANNEL_ID) == null) {
            nm.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, text(context, "noti_channel_name", "Anbu"), NotificationManager.IMPORTANCE_HIGH),
            )
        }
        return Notification.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true) // 결과로 바뀔 때 다시 울리지 않는다
    }

    private fun button(context: Context, title: String, body: String): Notification.Action {
        val intent = Intent(context, SelfCareOkReceiver::class.java)
            .putExtra(EXTRA_TITLE, title)
            .putExtra(EXTRA_BODY, body)
        val pending = PendingIntent.getBroadcast(
            context, REQUEST_BUTTON, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return Notification.Action.Builder(null, text(context, "self_care_ok_action"), pending).build()
    }

    private fun open(context: Context, tapType: String?, requestCode: Int): PendingIntent? {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return null
        if (tapType != null) intent.putExtra(MainActivity.EXTRA_TAP_TYPE, tapType)
        return PendingIntent.getActivity(
            context, requestCode, intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }
}
