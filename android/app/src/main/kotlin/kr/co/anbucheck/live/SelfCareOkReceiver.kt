package kr.co.anbucheck.live

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.util.Log
import org.json.JSONObject

/**
 * 매일 묻는 알림의 [괜찮아요] 버튼 — **앱을 열지 않고** 서버에 전한다.
 *
 * 1. `POST /self-care/confirm` → 결과를 같은 자리의 알림으로 보여 준다. **서버가 받았을 때만** "확인되었습니다".
 * 2. 오늘 안부가 아직 안 나갔으면 이어서 안부도 보낸다(보호자에게 가는 오늘 안부). 정시 전송과 같은 코드·락·표시를
 *    쓰므로 이미 보냈거나 예약시각 전이면 아무것도 하지 않는다. 실패해도 결과 알림은 바꾸지 않는다 — 워커가 다시 보낸다.
 *
 * 시간: 알림 버튼으로 깨어난 앱은 절전 중에도 약 30초 동안 통신할 수 있다. 확인 8초 + 안부 15초로 그 안에 끝낸다.
 */
class SelfCareOkReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val title = intent.getStringExtra(SelfCareOkNotice.EXTRA_TITLE) ?: ""
        val body = intent.getStringExtra(SelfCareOkNotice.EXTRA_BODY) ?: ""
        SelfCareOkNotice.post(app, SelfCareOkNotice.sending(app, title, body))

        val pending = goAsync()
        Thread {
            try {
                val startedAt = SystemClock.elapsedRealtime()
                val sender = V2HeartbeatSender(app)
                val (code, response) = sender.confirmSelfCare(SelfCareOkNotice.text(app, "locale"), CONFIRM_LIMIT_MS)
                Log.i(TAG, "OK_BUTTON confirm http=$code ms=${SystemClock.elapsedRealtime() - startedAt}")
                when {
                    code in 200..299 -> {
                        SelfCareOkNotice.post(app, SelfCareOkNotice.done(app, message(response)))
                        sendHeartbeat(sender)
                    }
                    // 등록을 해지한 뒤 남아 있던 알림 — 물어볼 일이 없어졌다.
                    code == 404 -> app.getSystemService(NotificationManager::class.java)
                        ?.cancel(SelfCareOkNotice.TAG, SelfCareOkNotice.ID)
                    else -> SelfCareOkNotice.post(app, SelfCareOkNotice.failed(app, title, body))
                }
            } catch (e: Exception) {
                Log.e(TAG, "OK_BUTTON 예외", e)
                SelfCareOkNotice.post(app, SelfCareOkNotice.failed(app, title, body))
            } finally {
                pending.finish()
            }
        }.start()
    }

    /** 확인은 이미 전해졌다 — 여기서 무엇이 잘못돼도 "확인되었습니다"를 바꾸지 않는다. */
    private fun sendHeartbeat(sender: V2HeartbeatSender) {
        val outcome = try {
            sender.handle(emptyMap(), SystemClock.elapsedRealtime() + HEARTBEAT_LIMIT_MS, okButton = true)
        } catch (e: Exception) {
            Log.e(TAG, "OK_BUTTON 안부 전송 예외", e)
            V2HeartbeatSender.Outcome.FAILED
        }
        Log.i(TAG, "OK_BUTTON heartbeat outcome=$outcome")
    }

    private fun message(response: String?): String? = try {
        response?.let { JSONObject(it) }?.takeUnless { it.isNull("message") }?.optString("message")
    } catch (_: Exception) {
        null
    }

    companion object {
        private const val TAG = "AnbuSelfCare"
        private const val CONFIRM_LIMIT_MS = 8_000
        private const val HEARTBEAT_LIMIT_MS = 15_000L
    }
}
