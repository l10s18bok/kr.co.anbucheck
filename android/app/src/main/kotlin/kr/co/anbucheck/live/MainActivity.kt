package kr.co.anbucheck.live

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val hibernationChannel = "anbucheck/hibernation"
    private val deviceIdChannel = "anbucheck/device_id"

    /** 지난 일별 걸음수 조회(지난 걸음수 채우기) — 포그라운드 전용. [StepHistoryReader] 참조. */
    private val stepHistoryChannel = "anbucheck/step_history"

    // Doze 관통 알람 실측 프로브 (Phase 1). 포그라운드 전용 채널이면 충분하다 —
    // 리시버가 발화 때마다 스스로 다음 날로 재무장하므로 1회만 무장하면 된다.
    private val heartbeatAlarmChannel = "anbucheck/heartbeat_alarm"

    /** FCM v2 알림(Kotlin이 직접 게시) 탭을 Dart로 넘기는 채널 — FcmService가 받는다. */
    private var v2TapChannel: MethodChannel? = null

    /**
     * Dart(`FcmService.init`)가 `takeLaunchTap`을 부르기 전에 온 탭을 보관한다.
     *
     * ⚠️ 프로세스만 죽고 태스크가 남은 상태(스와이프 종료·저메모리 킬)에서 알림을 탭하면 시스템이
     * 액티비티를 다시 만든 뒤 **`onNewIntent`로** 탭을 넘긴다(`START_DELIVERED_TO_TOP`, 2026-11-28
     * 에뮬레이터 실측). 그때 Dart는 아직 Splash 중이라, 바로 라우팅하면 Splash의 대시보드 이동이
     * 덮어써 safety_home·안내 다이얼로그가 사라진다. 그래서 Dart가 준비를 알리기 전의 탭은 여기에
     * 담아 두고 콜드 스타트 경로(`pendingLaunchFcmType`)로 넘긴다.
     */
    private var pendingTap: String? = null
    private var dartReady = false

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val type = intent.getStringExtra(EXTRA_TAP_TYPE) ?: return
        intent.removeExtra(EXTRA_TAP_TYPE)
        if (launchedFromHistory(intent)) return // 최근 앱에서 다시 연 것 — 탭이 아니다
        Log.i("AnbuFcmV2", "TAP onNewIntent type=$type dartReady=$dartReady")
        if (dartReady) {
            v2TapChannel?.invokeMethod("onTap", type) // 앱이 떠 있을 때 — 즉시 라우팅
        } else {
            pendingTap = type // Splash 중 — takeLaunchTap이 가져간다
        }
    }

    private fun launchedFromHistory(intent: Intent): Boolean =
        (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        dartReady = false
        v2TapChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, V2_TAP_CHANNEL).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    // 콜드 스타트 탭 — Dart가 init에서 한 번 읽어 간다(읽으면 소비). 이후 탭은 onTap으로.
                    "takeLaunchTap" -> {
                        // ⚠️ 최근 앱 목록에서 다시 열면 시스템이 **처음 launch intent를 extra째** 다시 준다
                        // (removeExtra는 저장된 태스크 기록에 반영되지 않는다). 영수증 탭(`receipt`)은 위치를
                        // 바로 보내므로, 그 재전달을 탭으로 읽으면 탭 없이 위치가 나간다 — 걸러 낸다.
                        val fromIntent = intent?.takeUnless { launchedFromHistory(it) }
                            ?.getStringExtra(EXTRA_TAP_TYPE)
                        val type = pendingTap ?: fromIntent
                        pendingTap = null
                        intent?.removeExtra(EXTRA_TAP_TYPE)
                        dartReady = true
                        Log.i("AnbuFcmV2", "TAP takeLaunchTap type=$type")
                        result.success(type)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, stepHistoryChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "readDaily" -> {
                        val days = call.argument<Int>("days") ?: 0
                        val appContext = applicationContext
                        // Tasks.await는 메인 스레드에서 예외를 던진다 — 별도 스레드에서 읽고 결과만 메인으로.
                        Thread {
                            val map = StepHistoryReader.readDaily(appContext, days)
                            Handler(Looper.getMainLooper()).post { result.success(map) }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceIdChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Settings.Secure.ANDROID_ID(SSAID) — 기기별 고유값, 공장 초기화 시에만 변경.
                    // device_info_plus의 AndroidDeviceInfo.id는 Build.ID(펌웨어 빌드 식별자)라
                    // 같은 기종·같은 빌드의 모든 기기가 동일한 값을 반환하므로 사용 금지.
                    "getAndroidId" -> {
                        val id = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                        result.success(id)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, heartbeatAlarmChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "arm" -> {
                        val hour = call.argument<Int>("hour") ?: 18
                        val minute = call.argument<Int>("minute") ?: 0
                        HeartbeatAlarmReceiver.arm(applicationContext, hour, minute)
                        result.success(true)
                    }
                    "cancel" -> {
                        HeartbeatAlarmReceiver.cancel(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hibernationChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAutoRevokeWhitelisted" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            result.success(packageManager.isAutoRevokeWhitelisted)
                        } else {
                            result.success(true)
                        }
                    }
                    "isBatteryUnrestricted" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "openBatterySettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "openAutoRevokeSettings" -> {
                        val opened = openAutoRevokeSettings()
                        result.success(opened)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// API 30+ 에서는 자동 권한 회수 토글 화면으로 직행, 미지원/실패 시 앱 정보 페이지로 폴백
    private fun openAutoRevokeSettings(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                val intent = Intent(Intent.ACTION_AUTO_REVOKE_PERMISSIONS).apply {
                    data = Uri.fromParts("package", packageName, null)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                return true
            } catch (e: ActivityNotFoundException) {
                // OEM 가로채기 실패 → 폴백
            } catch (e: Exception) {
                // 폴백
            }
        }
        return try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.fromParts("package", packageName, null)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    companion object {
        /** FCM v2 알림 탭 → Dart로 넘길 알림 타입(`AnbuMessagingService`가 넣는다). */
        const val EXTRA_TAP_TYPE = "kr.co.anbucheck.live.V2_TAP_TYPE"
        const val V2_TAP_CHANNEL = "anbucheck/v2_tap"
    }
}
