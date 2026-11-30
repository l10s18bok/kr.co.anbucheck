package kr.co.anbucheck.live

import android.Manifest
import android.content.Context
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.os.BatteryManager
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.fitness.FitnessLocal
import com.google.android.gms.fitness.LocalRecordingClient
import com.google.android.gms.fitness.data.LocalDataType
import com.google.android.gms.fitness.request.LocalDataReadRequest
import com.google.android.gms.tasks.Tasks
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.util.TimeZone
import java.util.concurrent.TimeUnit

/**
 * FCM v2 정각 트리거를 받았을 때 **Flutter 엔진 없이** 안부를 보낸다.
 *
 * Dart `HeartbeatService._executeInternal`의 정시 전송과 같은 payload·키·마커를 쓴다 — 두 경로가
 * 같은 날 서로를 "이미 보냄"으로 인식해야 하기 때문이다. 설계 결정은
 * `.ref/Android-FCM-v2-정시트리거-체크리스트.md` §0(D5~D11).
 *
 * ⚠️ 이 클래스는 보류 큐(`flutter.pending_heartbeat`)를 건드리지 않는다. 큐 규칙
 * (`clearPendingIfMatches`, 날짜별 마커 귀속)을 여기서 다시 구현하다 틀리면 걸음수가
 * 조용히 사라진다 — 지난 날짜 메모는 Dart 워커가 비운다(D9).
 */
class V2HeartbeatSender(private val context: Context) {

    enum class Outcome { SENT, ALREADY_SENT, SKIP_NOT_SUBJECT, SKIP_STALE, SKIP_EARLY, FAILED }

    private val prefs: SharedPreferences =
        context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)

    /**
     * @param deadlineElapsed SDK가 알려 준 처리 마감(elapsedRealtime). 그 전에 끝내야 원본 알림이
     *   타임아웃으로 대신 뜨지 않는다.
     */
    fun handle(data: Map<String, String>, deadlineElapsed: Long, v2Meta: JSONObject? = null): Outcome {
        val startedAt = SystemClock.elapsedRealtime()
        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val todayStr = today.toString() // yyyy-MM-dd — Dart formatYmd와 같다

        // D4b: 대상자가 아니면 보내지 않는다(순수 보호자 기기). 원본 경고도 띄우지 않는다.
        val role = prefs.getString("flutter.user_role", null)
        val isAlsoSubject = prefs.getBoolean("flutter.is_also_subject", false)
        if (role != "subject" && !isAlsoSubject) return Outcome.SKIP_NOT_SUBJECT

        // D11: 자정을 넘겨 배달된 어제 트리거로 오늘 슬롯을 소비하지 않는다(ios_nse §14.5).
        val fireDate = data["fire_date"]
        if (fireDate != null && fireDate != todayStr) {
            Log.i(TAG, "SKIP stale fire_date=$fireDate today=$todayStr")
            return Outcome.SKIP_STALE
        }

        // D6: 오늘 이미 보냈으면(periodic·포그라운드가 먼저 보낸 날) 전송 생략.
        if (prefs.getString("flutter.last_heartbeat_date", null) == todayStr) {
            return Outcome.ALREADY_SENT
        }

        val deviceId = prefs.getString("flutter.device_id", null)
        val token = prefs.getString("flutter.device_token", null)
        val baseUrl = prefs.getString("flutter.api_base_url", null)
        if (deviceId.isNullOrEmpty() || token.isNullOrEmpty() || baseUrl.isNullOrEmpty()) {
            Log.w(TAG, "FAIL no-credentials id=${deviceId != null} token=${token != null} url=${baseUrl != null}")
            return Outcome.FAILED
        }

        val hour = readInt("flutter.heartbeat_hour", 18)
        val minute = readInt("flutter.heartbeat_minute", 0)
        val scheduledKey = "${todayStr}_${pad(hour)}:${pad(minute)}"

        // 예약시각보다 이르게 온 트리거로 **오늘 슬롯을 소비하지 않는다** — 소비하면 그날 걸음수가
        // 그 시각에 고정되고 정시 전송이 "이미 보냄"으로 스킵된다(2026-11-28 실기기: 관리자 시험 발송이
        // 19:06에 나가 19:30·20:00 예약 두 기기의 오늘 안부를 앞당겨 버렸다). 운영 서버는 정각 전에
        // 보내지 않지만(fire ≤ now) 그 전제를 앱이 이중으로 지킨다. Dart 워커의 "-15분" 가드와 같은
        // 여유 — 기기 시계가 서버보다 몇 초 늦어도 정각 트리거를 버리지 않게 한다.
        val scheduledToday = LocalDate.now(zone).atTime(hour, minute).atZone(zone)
        if (java.time.ZonedDateTime.now(zone).isBefore(scheduledToday.minusMinutes(EARLY_TOLERANCE_MIN))) {
            Log.i(TAG, "SKIP early now<${pad(hour)}:${pad(minute)}-${EARLY_TOLERANCE_MIN}m")
            return Outcome.SKIP_EARLY
        }

        val steps = readTodaySteps(zone, today, minOf(STEPS_LIMIT_MS, remaining(deadlineElapsed) - NET_RESERVE_MS))
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val interactive = pm.isInteractive
        // Dart 판정과 같은 의미: 걸음 > 0 또는 발화 순간 화면 켜짐이면 활동 있음.
        val suspicious = !((steps ?: 0) > 0 || interactive)
        val battery = readBattery()

        val payload = JSONObject().apply {
            put("device_id", deviceId)
            put("timestamp", Instant.now().toString())
            if (steps != null) put("steps_delta", steps)
            put("suspicious", suspicious)
            if (battery != null) put("battery_level", battery)
            put("scheduled_key", scheduledKey)
            // 시간대는 OS 조회값만(서울 폴백 금지, PRD §2.2.3).
            TimeZone.getDefault().id?.let { put("timezone", it) }
            // 체크리스트 Phase C — 어느 경로가 보냈나 / 오늘 v2 콜백이 불렸나(서버 ③ 입력) / 기기 상태
            put("trigger", "fcm_v2")
            put("v2_capable", true)
            put("v2_received", true)
            put("diag", V2State.diagSnapshot(context).also { d ->
                v2Meta?.let { m -> m.keys().forEach { k -> d.put(k, m.get(k)) } }
            })
        }

        val netBudget = remaining(deadlineElapsed) - FINISH_RESERVE_MS
        if (netBudget < MIN_NET_MS) {
            Log.w(TAG, "FAIL budget remainingMs=${remaining(deadlineElapsed)}")
            logSend(false, scheduledKey, steps, suspicious, startedAt, "budget")
            return Outcome.FAILED
        }

        val (code, body) = post("$baseUrl/api/v1/heartbeat", token, payload, netBudget.toInt())
        val ok = code in 200..299
        logSend(ok, scheduledKey, steps, suspicious, startedAt, "http=$code")
        if (!ok) return Outcome.FAILED
        // ① 서버 신호 — 앱을 열지 않는 기기는 이 응답이 사실상 유일한 수신 경로다.
        try {
            val json = body?.let { JSONObject(it) }
            if (json != null && json.has("android_v2_active") && !json.isNull("android_v2_active")) {
                V2State.storeServerSignal(prefs, json.getBoolean("android_v2_active"), today)
            }
        } catch (e: Exception) {
            Log.w(TAG, "응답 파싱 실패(무시): ${e.javaClass.simpleName}")
        }

        // D5: Dart가 읽는 마커를 **commit()으로** 즉시 기록 — 콜백 직후 프로세스가 죽어도 남게.
        val now = LocalTime.now(zone)
        prefs.edit()
            .putString("flutter.last_heartbeat_date", todayStr)
            .putString("flutter.last_heartbeat_time", "${pad(now.hour)}:${pad(now.minute)}")
            .putString("flutter.last_scheduled_key", scheduledKey)
            // Dart `_onHeartbeatSent`가 돌지 않은 날 — 워커가 이 값을 보고 보류 메모 전송 +
            // periodic 재우기를 대신한다(heartbeat_worker_service.dart `_v2SentDateKey`, D8·D9).
            .putString("flutter.v2_sent_date", todayStr)
            .commit()
        return Outcome.SENT
    }

    /** 오늘 0시~지금 걸음수. pedometer_2와 같은 소스(Local Recording API). 실패·시간 초과는 null. */
    private fun readTodaySteps(zone: ZoneId, today: LocalDate, limitMs: Long): Int? {
        if (limitMs <= 0) return null
        if (context.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) != PackageManager.PERMISSION_GRANTED) {
            return null
        }
        val gms = GoogleApiAvailability.getInstance()
            .isGooglePlayServicesAvailable(context, LocalRecordingClient.LOCAL_RECORDING_CLIENT_MIN_VERSION_CODE)
        if (gms != ConnectionResult.SUCCESS) return null

        // ⚠️ 시간 제한은 벽시계로 다시 확인한다 — 딥 Doze에서 걸음수 조회가 33초 걸리고 Dart
        // 타이머가 발화하지 않은 실측이 있다(필드노트 2026-08-23).
        val wallDeadline = System.currentTimeMillis() + limitMs
        return try {
            val client = FitnessLocal.getLocalRecordingClient(context)
            Tasks.await(client.subscribe(LocalDataType.TYPE_STEP_COUNT_DELTA), limitMs, TimeUnit.MILLISECONDS)
            val left = wallDeadline - System.currentTimeMillis()
            if (left <= 0) return null
            val start = today.atStartOfDay(zone).toEpochSecond()
            val end = Instant.now().epochSecond
            if (end <= start) return 0
            val request = LocalDataReadRequest.Builder()
                .aggregate(LocalDataType.TYPE_STEP_COUNT_DELTA)
                .bucketByTime(1, TimeUnit.DAYS)
                .setTimeRange(start, end, TimeUnit.SECONDS)
                .build()
            val response = Tasks.await(client.readData(request), left, TimeUnit.MILLISECONDS)
            if (System.currentTimeMillis() > wallDeadline) return null
            var steps = 0
            for (dataSet in response.buckets.flatMap { it.dataSets }) {
                for (dp in dataSet.dataPoints) {
                    for (field in dp.dataType.fields) steps += dp.getValue(field).asInt()
                }
            }
            steps
        } catch (e: Exception) {
            Log.w(TAG, "steps 조회 실패: ${e.javaClass.simpleName}")
            null
        }
    }

    /**
     * ⚠️ 연결·읽기 시간 제한을 **하나의 마감**에서 나눈다. 각각에 전체 예산을 주면 최악이 예산의
     * 두 배가 되고, 그 사이 GMS가 원본("아직 전하지 못했습니다")을 띄운 뒤에 서버에는 안부가
     * 도착하는 모순이 생긴다(느린 망 + 딥 Doze에서 바로 그 경우가 난다).
     */
    /** @return (HTTP 코드 — 연결 실패 -1, 마감 초과 -2, 성공 응답 본문 또는 null) */
    private fun post(url: String, token: String, body: JSONObject, budgetMs: Int): Pair<Int, String?> {
        val wallDeadline = System.currentTimeMillis() + budgetMs
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(url).openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = (budgetMs * 0.4).toInt().coerceAtLeast(1)
                doOutput = true
                setRequestProperty("Content-Type", "application/json; charset=utf-8")
                setRequestProperty("Authorization", "Bearer $token")
            }
            conn.connect()
            val left = wallDeadline - System.currentTimeMillis()
            if (left <= 0) return Pair(-2, null)
            conn.readTimeout = left.toInt()
            conn.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            val code = conn.responseCode
            if (System.currentTimeMillis() > wallDeadline) {
                // 응답은 받았지만 마감을 넘겼다 — 성공으로 처리하되 기록은 남긴다.
                Log.w(TAG, "POST 마감 초과 후 응답 code=$code")
            }
            // 본문은 성공일 때만, 작게 읽는다(응답은 수십 바이트). 읽기 실패는 신호만 잃고 전송은 성공이다.
            val text = if (code in 200..299) {
                try { conn.inputStream.bufferedReader(Charsets.UTF_8).use { it.readText().take(4096) } } catch (_: Exception) { null }
            } else null
            Pair(code, text)
        } catch (e: Exception) {
            Log.w(TAG, "POST 실패: ${e.javaClass.simpleName}: ${e.message}")
            Pair(-1, null)
        } finally {
            conn?.disconnect()
        }
    }

    private fun readBattery(): Int? = try {
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY).takeIf { it in 0..100 }
    } catch (e: Exception) {
        null
    }

    /** shared_preferences는 Dart int를 putLong으로 저장한다(필드노트 §알람 예약시각). */
    private fun readInt(key: String, fallback: Int): Int = try {
        prefs.getLong(key, fallback.toLong()).toInt()
    } catch (e: ClassCastException) {
        try { prefs.getInt(key, fallback) } catch (e2: Exception) { fallback }
    }

    private fun remaining(deadlineElapsed: Long) = deadlineElapsed - SystemClock.elapsedRealtime()

    private fun pad(v: Int) = v.toString().padStart(2, '0')

    private fun logSend(ok: Boolean, key: String, steps: Int?, suspicious: Boolean, startedAt: Long, note: String) {
        Log.d(
            "HeartbeatSend",
            "${if (ok) "OK" else "FAIL"} src=fcm_v2 key=$key steps=$steps suspicious=$suspicious " +
                "ms=${SystemClock.elapsedRealtime() - startedAt} $note",
        )
    }

    companion object {
        private const val TAG = "AnbuFcmV2"
        private const val STEPS_LIMIT_MS = 5_000L
        private const val NET_RESERVE_MS = 6_000L   // 걸음수 조회 뒤 전송에 남겨 둘 최소 시간
        private const val FINISH_RESERVE_MS = 1_500L // 응답을 돌려줄 여유
        private const val MIN_NET_MS = 2_000L
        private const val EARLY_TOLERANCE_MIN = 15L
    }
}
