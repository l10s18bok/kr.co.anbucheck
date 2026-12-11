package kr.co.anbucheck.screen_state

import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.os.PowerManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/// PowerManager.isInteractive() 조회 및 알림 취소를 제공하는 경량 플러그인.
///
/// WorkManager가 생성하는 백그라운드 FlutterEngine에서도 동작하도록
/// FlutterPlugin 인터페이스로 구현 — GeneratedPluginRegistrant가 UI/백그라운드
/// 양쪽 엔진 모두에 자동 등록한다.
class ScreenStatePlugin : FlutterPlugin, MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "kr.co.anbucheck/screen_state")
        channel.setMethodCallHandler(this)
        context = binding.applicationContext
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "isInteractive" -> {
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                result.success(pm.isInteractive)
            }
            "cancelNotificationsByTag" -> {
                val tag = call.argument<String>("tag")
                var matchedCount = 0
                if (tag != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    val matched = nm.activeNotifications.filter { it.tag == tag }
                    matchedCount = matched.size
                    matched.forEach { nm.cancel(it.tag, it.id) }
                    // Samsung One UI 등 일부 OEM에서 백그라운드 컨텍스트의
                    // activeNotifications가 FCM 수신 알림을 누락하는 경우가 있다.
                    // FCM은 explicit id 없이 tagged 알림을 항상 id=0으로 발행하므로
                    // matched 0건이면 직접 취소한다(no-op if not present).
                    if (matchedCount == 0) {
                        nm.cancel(tag, 0)
                    }
                }
                result.success(matchedCount)
            }
            "clearDeliveredNotifications" -> {
                // 보호자 알림을 탭해 알림 목록으로 들어갈 때만 불린다 — **알림 목록에서 볼 수 있는 알림만** 지운다
                // (2026-12-11 사용자 결정). 서버 보호자 알림은 태그가 `anbu_subject_<대상자 id>`다(서버 push_service
                // `group_key`, 앱이 앞에 있을 때 Dart가 띄운 것도 같은 태그). 허용목록이라 나머지는 남는다 —
                // 전달 영수증(`anbu_receipt`, 위치 버튼), 내 안부 미전송 칸(`anbu_safety_net`), 구독 알림
                // (`anbu_subject_default` — 대상자 id가 없다, 알림 목록에 없다).
                //
                // 표시된(posted) 알림만 대상이다 — flutter_local_notifications의 zonedSchedule
                // 예약분은 AlarmManager PendingIntent라 아직 post되지 않아 activeNotifications에
                // 없다(trial_ended 단발 예약 등이 살아남아야 한다).
                val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.activeNotifications
                    .filter { val t = it.tag ?: ""; t.startsWith("anbu_subject_") && t != "anbu_subject_default" }
                    .forEach { nm.cancel(it.tag, it.id) }
                result.success(null)
            }
            "nativeLog" -> {
                // ⚠️ **릴리스에서 Dart 로그는 안 나온다.** `main()`과 worker 콜백이
                // `kReleaseMode`에서 `debugPrint`를 빈 함수로 덮어쓰기 때문이다.
                // 그래서 Play 내부 테스트 빌드(=릴리스)로 현장을 진단하려면 Dart가
                // **네이티브 `Log.d`를 직접 거쳐야** 한다.
                //
                // 이 플러그인은 정식 FlutterPlugin이라 `GeneratedPluginRegistrant`가
                // **WorkManager 백그라운드 엔진에도 자동 등록**한다 — `MainActivity`에
                // 붙인 MethodChannel과 달리 워커 isolate에서도 호출된다.
                //
                // ⚠️ 진단 전용이다. 개인정보·토큰·서버 응답 본문을 넘기지 말 것
                // (logcat은 같은 기기의 다른 앱이 읽을 수 없지만 adb로는 평문이다).
                val tag = call.argument<String>("tag") ?: "Anbu"
                val message = call.argument<String>("message") ?: ""
                android.util.Log.d(tag, message)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

}
