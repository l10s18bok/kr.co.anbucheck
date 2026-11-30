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
 * FCM v2 되돌림 장치(체크리스트 Phase C ①②)의 **앱 쪽 상태와 판정 규칙**.
 *
 * ## 무엇을 정하나
 * 알람(0차)·WorkManager one-off·periodic을 예약시각 **+5분**으로 미룰지. v2가 정각에 보내는 기기에서만
 * 미룬다 — 그래야 v2(정각, 20초 이내)와 겹치지 않고, v2가 실패한 날의 백업으로만 동작한다.
 * v2가 오지 않는 기기에서 미루면 **매일 안부가 5분 늦게** 나간다. 그래서 두 조건이 모두 참일 때만 미룬다.
 *
 *  ① 서버가 "이 기기에 v2를 보내는 중"이라고 말했다(`android_v2_active` — heartbeat 응답·`/devices/me`).
 *     서버 스위치를 내리거나 기기를 자동 제외하면 다음 응답에서 false가 된다.
 *  ② v2가 실제로 오고 있다 — 마지막 v2 수신일(없으면 ①이 켜진 날)이 **어제 이후**다. 그제 이전이면
 *     (= 어제도 안 왔다) 끈다. 구글 쪽 중단·서버 정지·①의 응답 유실을 앱 혼자서 덮는다. 다시 오면 다시 켜진다.
 *
 * 꺼진 상태 = v2 이전 버전과 같은 동작(알람·one-off 정각)이라, 잘못 꺼져도 최악이 기존 동작이다.
 *
 * ⚠️ **같은 규칙이 Dart에도 있다**(`lib/app/core/utils/android_v2_state.dart` `AndroidV2State.shiftActive`) —
 * WorkManager 백그라운드 isolate에는 MethodChannel이 없어 Kotlin을 부를 수 없기 때문이다. 키·규칙을 바꾸면
 * 두 파일을 함께 고친다. 어긋나면 알람과 one-off이 서로 다른 시각에 뜬다.
 *
 * 키는 Flutter SharedPreferences 파일(`FlutterSharedPreferences`, 접두어 `flutter.`)에 둔다 — Dart가 같은 값을 읽는다.
 */
object V2State {
    const val PREFS = "FlutterSharedPreferences"
    const val KEY_ACTIVE = "flutter.android_v2_active"
    const val KEY_ACTIVE_SINCE = "flutter.android_v2_active_since"
    const val KEY_RECEIVED_DATE = "flutter.v2_received_date"
    /** 프로세스 시작 때 찍은 기기 상태(JSON 문자열) — Dart 전송이 `diag`로 싣는다. */
    const val KEY_DIAG = "flutter.device_diag"

    /** 마지막 v2 수신일이 이보다 오래되면(일) 미루기를 끈다 — 1이면 "어제 이후". */
    private const val MAX_SILENT_DAYS = 1L
    const val SHIFT_MINUTES = 5

    /** 1.3.7+71~1.3.8+73 시험 빌드가 저장한 시험 플래그 — 새 키가 아직 없을 때만 대신 읽는다(아래). */
    private const val KEY_LEGACY_TEST = "flutter.android_v2_test"

    /** 알람·one-off를 예약시각 +[SHIFT_MINUTES]분으로 미룰지(위 ①②). */
    fun shiftActive(prefs: SharedPreferences, today: LocalDate): Boolean {
        // 새 키가 없으면(시험 빌드에서 업데이트한 직후, 서버 응답을 아직 못 받음) 옛 시험 플래그를 쓴다 —
        // 안 그러면 업데이트의 MY_PACKAGE_REPLACED 재무장이 정각으로 잡혀 그날 v2와 알람이 겹친다.
        // 프로덕션 기기는 옛 플래그가 없으므로(false) 영향이 없다.
        val active = try {
            if (prefs.contains(KEY_ACTIVE)) prefs.getBoolean(KEY_ACTIVE, false)
            else prefs.getBoolean(KEY_LEGACY_TEST, false)
        } catch (_: Throwable) { false }
        if (!active) return false
        val ref = listOfNotNull(date(prefs, KEY_RECEIVED_DATE), date(prefs, KEY_ACTIVE_SINCE)).maxOrNull()
            ?: return true // 켜진 날 기록이 아직 없다 — 서버 말을 믿는다(다음 저장 때 오늘로 찍힌다)
        return !ref.isBefore(today.minusDays(MAX_SILENT_DAYS))
    }

    fun shiftMinutes(prefs: SharedPreferences, today: LocalDate): Int =
        if (shiftActive(prefs, today)) SHIFT_MINUTES else 0

    /**
     * 서버 신호 저장. false→true로 바뀌었거나 켜진 날 기록이 없으면 오늘을 켜진 날로 찍는다 —
     * 아직 v2를 한 번도 받지 못한 기기가 ②에 걸려 곧바로 꺼지지 않게(첫날의 기준점).
     * `null`(서버 조회 실패·구버전 서버)이면 아무것도 바꾸지 않는다.
     */
    fun storeServerSignal(prefs: SharedPreferences, active: Boolean?, today: LocalDate) {
        if (active == null) return
        val prev = try { prefs.getBoolean(KEY_ACTIVE, false) } catch (_: Throwable) { false }
        val edit = prefs.edit().putBoolean(KEY_ACTIVE, active)
        if (active && (!prev || prefs.getString(KEY_ACTIVE_SINCE, null) == null)) {
            edit.putString(KEY_ACTIVE_SINCE, today.toString())
        }
        edit.commit()
    }

    /** v2 콜백이 불렸다 — 전송 여부와 무관하게 "v2가 이 기기에 오고 있다"는 사실. */
    fun markReceived(prefs: SharedPreferences, today: LocalDate) {
        prefs.edit().putString(KEY_RECEIVED_DATE, today.toString()).commit()
    }

    fun receivedToday(prefs: SharedPreferences, today: LocalDate): Boolean =
        date(prefs, KEY_RECEIVED_DATE) == today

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

    private fun date(prefs: SharedPreferences, key: String): LocalDate? = try {
        prefs.getString(key, null)?.let { LocalDate.parse(it) }
    } catch (_: Throwable) {
        null
    }
}
