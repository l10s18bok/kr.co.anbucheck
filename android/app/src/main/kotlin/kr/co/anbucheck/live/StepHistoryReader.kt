package kr.co.anbucheck.live

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.android.gms.fitness.FitnessLocal
import com.google.android.gms.fitness.LocalRecordingClient
import com.google.android.gms.fitness.data.LocalDataType
import com.google.android.gms.fitness.request.LocalDataReadRequest
import com.google.android.gms.tasks.Tasks
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.concurrent.TimeUnit

/**
 * 지난 일별 걸음수 조회 — "지난 걸음수 채우기"(Dart `StepBackfillService`) 전용.
 *
 * Recording API(`LocalRecordingClient`)는 구독 이후 최대 10일치를 기기에 보관한다. **1시간 단위**
 * 묶음 조회 **한 번**으로 어제부터 [days]일치를 받아, 각 묶음의 시작 시각이 속한 **현지 날짜**로
 * 합산해 날짜별 값으로 돌려준다.
 *
 * ⚠️ 규칙
 * - **포그라운드 전용이다**(MainActivity 채널). 안부 전송 경로(워커·v2)에서 부르지 말 것 —
 *   딥 Doze에서 걸음수 조회 한 번에 33초가 걸린 실측이 있다(필드노트 2026-08-23).
 * - **메인 스레드에서 부르지 말 것** — `Tasks.await`는 메인 스레드에서 예외를 던진다.
 * - ⚠️ **하루 단위 묶음(`bucketByTime(1, DAYS)`)을 쓰지 말 것.** 요청 시작부터 고정 24시간으로
 *   자르므로 현지 자정에서 끊기지 않는다 — 서머타임이 끝나는 날 이후로는 묶음이 전날 23:00에
 *   시작해 날짜가 하나씩 밀리고 한 날이 두 번 더해진다. 1시간 묶음은 현지 시각이 바뀌어도 각
 *   묶음이 정확히 한 현지 날짜에 속한다(한국은 서머타임이 없지만 20개 언어 지역에서 쓴다).
 * - 날짜는 묶음의 **시작 시각**으로 정한다(순서 번호가 아니라) — 데이터 없는 묶음은 응답에서 빠질 수 있다.
 * - 데이터 포인트가 하나도 없는 날은 **"모름"(null)**이다. 0보로 바꾸지 말 것 — 폰이 꺼져
 *   있던 날을 "0보"로 채우게 된다. 0이 실제로 기록된 날은 0이다.
 * - 릴리스에서도 보이도록 `Log.i`로 소요 시간·날짜별 결과를 남긴다(Dart `debugPrint`는
 *   릴리스에서 무력화된다). 태그 `StepBackfill`.
 */
object StepHistoryReader {
    private const val TAG = "StepBackfill"
    private const val SUBSCRIBE_TIMEOUT_MS = 5_000L
    private const val READ_TIMEOUT_MS = 8_000L

    /** 날짜(yyyy-MM-dd) → 걸음수(null = 기록 없음). 조회 자체가 실패하면 null을 돌려준다. */
    fun readDaily(context: Context, days: Int): Map<String, Int?>? {
        if (days <= 0) return emptyMap()
        if (context.checkSelfPermission(Manifest.permission.ACTIVITY_RECOGNITION) != PackageManager.PERMISSION_GRANTED) {
            Log.i(TAG, "READ skip no-permission")
            return null
        }
        val gms = GoogleApiAvailability.getInstance()
            .isGooglePlayServicesAvailable(context, LocalRecordingClient.LOCAL_RECORDING_CLIENT_MIN_VERSION_CODE)
        if (gms != ConnectionResult.SUCCESS) {
            Log.i(TAG, "READ skip gms=$gms")
            return null
        }

        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val firstDay = today.minusDays(days.toLong())
        val startSec = firstDay.atStartOfDay(zone).toEpochSecond()
        val endSec = today.atStartOfDay(zone).toEpochSecond() // 오늘 자정까지 — 오늘은 제외

        val t0 = SystemClock.elapsedRealtime()
        return try {
            val client = FitnessLocal.getLocalRecordingClient(context)
            Tasks.await(client.subscribe(LocalDataType.TYPE_STEP_COUNT_DELTA), SUBSCRIBE_TIMEOUT_MS, TimeUnit.MILLISECONDS)
            val t1 = SystemClock.elapsedRealtime()
            val request = LocalDataReadRequest.Builder()
                .aggregate(LocalDataType.TYPE_STEP_COUNT_DELTA)
                .bucketByTime(1, TimeUnit.HOURS)
                .setTimeRange(startSec, endSec, TimeUnit.SECONDS)
                .build()
            val response = Tasks.await(client.readData(request), READ_TIMEOUT_MS, TimeUnit.MILLISECONDS)
            val t2 = SystemClock.elapsedRealtime()

            val result = linkedMapOf<String, Int?>()
            var d = firstDay
            while (d.isBefore(today)) {
                result[d.toString()] = null
                d = d.plusDays(1)
            }
            for (bucket in response.buckets) {
                val day = Instant.ofEpochSecond(bucket.getStartTime(TimeUnit.SECONDS)).atZone(zone).toLocalDate()
                val key = day.toString()
                if (!result.containsKey(key)) continue
                var points = 0
                var steps = 0
                for (dataSet in bucket.dataSets) {
                    for (dp in dataSet.dataPoints) {
                        points++
                        for (field in dp.dataType.fields) steps += dp.getValue(field).asInt()
                    }
                }
                if (points > 0) result[key] = (result[key] ?: 0) + steps
            }
            Log.i(
                TAG,
                "READ ok days=$days buckets=${response.buckets.size} subscribeMs=${t1 - t0} readMs=${t2 - t1} " +
                    "result=" + result.entries.joinToString(",") { "${it.key.substring(5)}:${it.value ?: "-"}" },
            )
            result
        } catch (e: Exception) {
            Log.w(TAG, "READ fail ${e.javaClass.simpleName} ms=${SystemClock.elapsedRealtime() - t0}")
            null
        }
    }
}
