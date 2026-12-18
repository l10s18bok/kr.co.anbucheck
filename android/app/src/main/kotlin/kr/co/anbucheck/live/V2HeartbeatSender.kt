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
 * 마커만으로는 **동시 진입**을 못 막는다(마커는 전송 성공 뒤에만 생긴다) — 그래서 Dart와 같은 SQLite 락
 * ([HeartbeatSharedLock])을 잡고, 잡은 뒤 마커를 다시 확인한다(2026-12-09).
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
     * @param okButton 나를 위한 안부의 [괜찮아요] 버튼으로 보내는가. 사람이 직접 누른 것이므로 활동 있음이고,
     *   v2 트리거를 받은 것이 아니므로 `v2_received`를 싣지 않는다.
     */
    fun handle(
        data: Map<String, String>,
        deadlineElapsed: Long,
        v2Meta: JSONObject? = null,
        okButton: Boolean = false,
    ): Outcome {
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

        // Dart 경로(알람 워커·one-off·periodic·포그라운드)와 **같은 SQLite 락**을 잡는다 — 마커는 전송 성공
        // 뒤에만 생기므로 락이 없으면 v2 전송 중에 들어온 Dart 경로가 같은 키를 또 보낸다(2026-12-09 삼성).
        val lock = HeartbeatSharedLock(context)
        var acquired = false
        try {
            when (acquireOrWait(lock, scheduledKey, todayStr, deadlineElapsed)) {
                LockWait.ALREADY_SENT -> return Outcome.ALREADY_SENT
                // 기다려도 앞 경로가 끝나지 않았다 — **물러나지 않고 락 없이 보낸다.** 딥 Doze에서 락을 쥔 Dart
                // 경로는 걸음수 조회만 33초 걸린 실측이 있고(필드노트 08-23), v2가 연 임시 허용 창을 넘기면 그
                // 경로는 실패한다. 여기서 FAILED로 물러나면 그날 아무도 못 보낸다. 끝날지 알 수 없는 경우의 중복은
                // 서버 dedup이 거른다(앱에서 가릴 수 있는 중복만 앱이 막는다).
                LockWait.TIMEOUT, LockWait.LOCKLESS -> {}
                LockWait.ACQUIRED -> {
                    acquired = true
                    // 락을 잡은 **뒤** 마커 재확인 — 앞선 경로가 보내고 락을 놓은 직후에 잡았을 수 있다.
                    if (prefs.getString("flutter.last_heartbeat_date", null) == todayStr) {
                        Log.i(TAG, "LOCK acquired → already-sent-after-lock key=$scheduledKey")
                        return Outcome.ALREADY_SENT
                    }
                }
            }
            return sendLocked(scheduledKey, todayStr, zone, today, deadlineElapsed, deviceId, token, baseUrl, v2Meta, startedAt, okButton)
        } finally {
            // 해제는 마커 commit **뒤**(sendLocked 안에서 commit 완료) — 순서가 바뀌면 해제와 마커 사이에 들어온
            // 경로가 둘 다 비어 있는 상태를 보고 또 보낸다.
            if (acquired) lock.release(scheduledKey)
            lock.close()
        }
    }

    private enum class LockWait { ACQUIRED, LOCKLESS, ALREADY_SENT, TIMEOUT }

    /**
     * 락을 잡거나, 다른 경로가 잡고 있으면 **예산 안에서 기다린다** — v2는 구제 경로라 바로 포기하지 않는다.
     * 기다리는 동안 마커가 오늘이 되면(그 경로가 성공) [LockWait.ALREADY_SENT], 그 경로가 실패해 락이
     * 풀리면 이어받아 보낸다. 전송에 쓸 시간(망 6초 + 여유 1.5초)만 남을 때까지 앞 경로가 끝나지 않으면
     * [LockWait.TIMEOUT] → **락 없이 보낸다**(호출부 주석). 락 DB가 없거나 알 수 없는 오류도 락 없이 보낸다
     * — 의심스러우면 보내는 쪽으로 실패하고, 그 중복은 서버 dedup이 거른다.
     */
    private fun acquireOrWait(lock: HeartbeatSharedLock, key: String, todayStr: String, deadlineElapsed: Long): LockWait {
        val waitFrom = SystemClock.elapsedRealtime()
        var held = false
        while (true) {
            if (prefs.getString("flutter.last_heartbeat_date", null) == todayStr) {
                Log.i(TAG, "LOCK wait ${SystemClock.elapsedRealtime() - waitFrom}ms → ALREADY_SENT key=$key")
                return LockWait.ALREADY_SENT
            }
            when (lock.tryAcquire(key)) {
                HeartbeatSharedLock.Acquire.ACQUIRED -> {
                    Log.i(
                        TAG,
                        if (held) "LOCK held→wait ${SystemClock.elapsedRealtime() - waitFrom}ms → acquired key=$key"
                        else "LOCK acquired key=$key",
                    )
                    return LockWait.ACQUIRED
                }
                HeartbeatSharedLock.Acquire.NO_DB -> {
                    Log.i(TAG, "LOCK no-db → lockless key=$key ${lock.lastError ?: ""}")
                    return LockWait.LOCKLESS
                }
                HeartbeatSharedLock.Acquire.ERROR -> {
                    Log.w(TAG, "LOCK error → lockless key=$key ${lock.lastError}")
                    return LockWait.LOCKLESS
                }
                HeartbeatSharedLock.Acquire.HELD -> {
                    held = true
                    if (remaining(deadlineElapsed) < NET_RESERVE_MS + FINISH_RESERVE_MS) {
                        Log.w(TAG, "LOCK held→wait ${SystemClock.elapsedRealtime() - waitFrom}ms → timeout → lockless key=$key ${lock.lastError ?: ""}")
                        return LockWait.TIMEOUT
                    }
                    SystemClock.sleep(LOCK_POLL_MS)
                }
            }
        }
    }

    /** 걸음수 조회 → 전송 → 마커 기록. 락은 호출부가 잡고 놓는다(마커 commit 뒤에 해제되도록). */
    private fun sendLocked(
        scheduledKey: String,
        todayStr: String,
        zone: ZoneId,
        today: LocalDate,
        deadlineElapsed: Long,
        deviceId: String,
        token: String,
        baseUrl: String,
        v2Meta: JSONObject?,
        startedAt: Long,
        okButton: Boolean,
    ): Outcome {
        val steps = readTodaySteps(zone, today, minOf(STEPS_LIMIT_MS, remaining(deadlineElapsed) - NET_RESERVE_MS))
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val interactive = pm.isInteractive
        // Dart 판정과 같은 의미: 걸음 > 0 또는 발화 순간 화면 켜짐이면 활동 있음.
        val suspicious = !((steps ?: 0) > 0 || interactive || okButton)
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
            put("trigger", if (okButton) "self_care_ok" else "fcm_v2")
            put("v2_capable", true)
            if (!okButton) put("v2_received", true)
            put("diag", V2State.diagSnapshot(context).also { d ->
                v2Meta?.let { m -> m.keys().forEach { k -> d.put(k, m.get(k)) } }
            })
        }

        val netBudget = remaining(deadlineElapsed) - FINISH_RESERVE_MS
        if (netBudget < MIN_NET_MS) {
            Log.w(TAG, "FAIL budget remainingMs=${remaining(deadlineElapsed)}")
            logSend(false, okButton, scheduledKey, steps, suspicious, startedAt, "budget")
            return Outcome.FAILED
        }

        val (code, respBody) = post("$baseUrl/api/v1/heartbeat", token, payload, netBudget.toInt())
        val ok = code in 200..299
        logSend(ok, okButton, scheduledKey, steps, suspicious, startedAt, "http=$code")
        if (!ok) return Outcome.FAILED
        // 구독이 끝나 안부 보내기가 멈췄는가(서버 `blocked`) — Dart `SendPauseStore`와 같은 키. 전송은 성공이라
        // 결과는 SENT 그대로이고, 알림은 띄우지 않는다(AnbuMessagingService). 앱 예약은 아래에서 따라 바꾼다.
        val blocked = try { respBody?.let { JSONObject(it).optBoolean("blocked", false) } ?: false } catch (_: Exception) { false }
        val wasBlocked = try { prefs.getBoolean("flutter.hb_send_blocked", false) } catch (_: Throwable) { false }
        // D5: Dart가 읽는 마커를 **commit()으로** 즉시 기록 — 콜백 직후 프로세스가 죽어도 남게.
        val now = LocalTime.now(zone)
        prefs.edit()
            .putString("flutter.last_heartbeat_date", todayStr)
            .putString("flutter.last_heartbeat_time", "${pad(now.hour)}:${pad(now.minute)}")
            .putString("flutter.last_scheduled_key", scheduledKey)
            // Dart `_onHeartbeatSent`가 돌지 않은 날 — 워커가 이 값을 보고 보류 메모 전송 +
            // periodic 재우기를 대신한다(heartbeat_worker_service.dart `_v2SentDateKey`, D8·D9).
            .putString("flutter.v2_sent_date", todayStr)
            .putBoolean("flutter.hb_send_blocked", blocked)
            .commit()
        // 멈추면 알람·워커를 지우고, 멈췄다가 풀렸으면(다시 결제 — 서버가 v2를 다시 보낸다) 알람을 다시 건다.
        if (blocked || wasBlocked) {
            try { HeartbeatAlarmReceiver.applySendPause(context, blocked) } catch (_: Throwable) {}
        }
        return Outcome.SENT
    }

    /**
     * 나를 위한 안부의 확인("괜찮아요") — 안부 보고가 아니라 별개의 요청이다.
     * @return (HTTP 코드, 성공 응답 본문). 로그인 정보가 없으면 -1.
     */
    fun confirmSelfCare(locale: String, limitMs: Int): Pair<Int, String?> {
        val token = prefs.getString("flutter.device_token", null)
        val baseUrl = prefs.getString("flutter.api_base_url", null)
        if (token.isNullOrEmpty() || baseUrl.isNullOrEmpty()) return Pair(-1, null)
        val body = JSONObject().apply { if (locale.isNotEmpty()) put("locale", locale) }
        return post("$baseUrl/api/v1/self-care/confirm", token, body, limitMs)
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

    private fun logSend(ok: Boolean, okButton: Boolean, key: String, steps: Int?, suspicious: Boolean, startedAt: Long, note: String) {
        Log.d(
            "HeartbeatSend",
            "${if (ok) "OK" else "FAIL"} src=${if (okButton) "self_care_ok" else "fcm_v2"} key=$key steps=$steps suspicious=$suspicious " +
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
        /** 다른 경로가 락을 쥐고 있을 때 재시도 간격. Dart 전송은 보통 1~2초 안에 끝난다. */
        private const val LOCK_POLL_MS = 250L
    }
}
