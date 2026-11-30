package kr.co.anbucheck.live

import android.app.ActivityManager
import android.app.NotificationManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.PowerManager
import org.json.JSONObject
import java.time.LocalDate

/**
 * FCM v2 구제 트리거의 **앱 쪽 기록**(체크리스트 Phase C — 측정·③ 입력).
 *
 * - v2 콜백이 불린 날짜(`v2_received_date`) — Dart 전송이 `v2_received`로 실어 서버 ③(기기별 자동 제외)이 쓴다.
 * - 프로세스 시작 때의 기기 상태 스냅샷(`device_diag`) — Dart 전송이 `diag`로 싣는다(통계 전용).
 *
 * ⚠️ **알람·워커를 미루는 판정은 없다**(2026-11-30 결정). 예전에는 v2 기기의 알람·one-off를 예약시각 +5분으로
 * 미뤘지만, 서버가 v2를 **예약시각 +10분에 "아직 안부가 없는 기기"에만** 보내도록 바뀌어 알람·워커는 언제나
 * 정각이다. 그래서 서버 신호(`android_v2_active`) 저장·2일 미수신 복귀도 없앴다 — v2가 멈춰도 동작이 바뀌지 않는다.
 *
 * 키는 Flutter SharedPreferences 파일(`FlutterSharedPreferences`, 접두어 `flutter.`)에 둔다 — Dart가 같은 값을 읽는다
 * (`lib/app/core/utils/android_v2_state.dart`).
 */
object V2State {
    const val PREFS = "FlutterSharedPreferences"
    const val KEY_RECEIVED_DATE = "flutter.v2_received_date"
    /** 프로세스 시작 때 찍은 기기 상태(JSON 문자열) — Dart 전송이 `diag`로 싣는다. */
    const val KEY_DIAG = "flutter.device_diag"

    /** v2 콜백이 불렸다 — 전송 여부와 무관하게 "v2가 이 기기에 오고 있다"는 사실. */
    fun markReceived(prefs: SharedPreferences, today: LocalDate) {
        prefs.edit().putString(KEY_RECEIVED_DATE, today.toString()).commit()
    }

    /**
     * 서버 `heartbeat_logs.diag`로 가는 기기 상태 스냅샷(통계·진단 전용 — 서버는 판정에 쓰지 않는다).
     * 권한이 필요 없는 조회만 쓴다. 실패한 항목은 빠진다.
     */
    fun diagSnapshot(context: Context): JSONObject {
        val o = JSONObject()
        o.put("sdk", Build.VERSION.SDK_INT)
        o.put("at", System.currentTimeMillis() / 1000)
        runCatching {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            o.put("bg_restricted", am.isBackgroundRestricted)
        }
        runCatching {
            val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            o.put("bucket", usm.appStandbyBucket)
        }
        runCatching {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            o.put("batt_unrestricted", pm.isIgnoringBatteryOptimizations(context.packageName))
            o.put("idle", pm.isDeviceIdleMode)
        }
        runCatching {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            o.put("notif", nm.areNotificationsEnabled())
        }
        return o
    }

    /** 프로세스 시작 때 한 번 — Dart 전송(워커·포그라운드)이 읽어 싣는다. */
    fun saveDiagSnapshot(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit().putString(KEY_DIAG, diagSnapshot(context).toString()).apply()
    }
}
