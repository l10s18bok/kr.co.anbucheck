import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:anbucheck/app/core/widgets/split_shell.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:screen_state/screen_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anbucheck/app/core/services/guardian_subject_service.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/data/datasources/local/nickname_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/notification_remote_datasource.dart';
import 'package:anbucheck/app/data/repositories/notification_repository_impl.dart';
import 'package:anbucheck/app/domain/usecases/get_notifications_usecase.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/core/services/location_share_service.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/step_backfill_service.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';
import 'package:anbucheck/app/modules/guardian_notifications/controllers/guardian_notifications_controller.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/routes/app_pages.dart';
import 'package:anbucheck/app/core/utils/device_timezone.dart';
import 'package:anbucheck/app/core/utils/safety_card_highlight.dart';

/// FCM 백그라운드 메시지 핸들러 (top-level 함수 필수)
/// heartbeat 트리거는 WorkManager/BGTaskScheduler로 전환 — FCM은 보호자 알림만 처리
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('[FCM] 백그라운드 메시지 수신: ${message.data['type']}');

  // ★ 릴리스 관측용 — 지금까지 "푸시가 도착했다"를 시스템 로그
  // (`Start proc … FlutterFirebaseMessagingReceiver`)로 **간접 추정**만 해 왔다.
  // 이 한 줄이 있으면 "푸시 도착 → 워커 발화"를 앱 로그만으로 직접 이어 읽는다.
  //
  // ⚠️ **반드시 try/catch로 감싼다.** 이 배경 isolate의 엔진은 firebase_messaging이
  // 띄우는 것이라 WorkManager 엔진과 **플러그인 등록 경로가 다르다**(같은 이유로
  // `anbucheck/heartbeat_alarm` MethodChannel이 백그라운드 엔진에서 no-op이 된 전례가
  // 있다). screen_state가 등록돼 있지 않으면 MissingPluginException이 나는데,
  // **배경 메시지 핸들러에서 잡히지 않은 예외는 로그가 없는 것보다 나쁘다.**
  try {
    await ScreenState.log('Fcm', 'received type=${message.data['type'] ?? "-"}');
  } catch (_) {}
}

/// 로컬 알림 탭 핸들러 (top-level 함수 필수)
/// payload는 JSON 문자열 `{"type": "...", "lat": "...", ...}` 또는 plain type 문자열 (하위 호환)
@pragma('vm:entry-point')
Future<void> onDidReceiveNotificationResponse(NotificationResponse response) async {
  final payload = response.payload;
  if (payload == null || payload.isEmpty) return;

  // Android "✅ 안부 전달 완료" 영수증 — 기존 안전망 경로(safety_net)를 그대로 탄다.
  // 위치는 [📍 위치 전달하기] 버튼(actionId)일 때만 보낸다 — 본문 탭은 앱만 연다.
  if (LocalAlarmService.isReceiptTap(payload)) {
    await _handleNotificationTap(LocalAlarmService.safetyNetPayload,
        receipt: true,
        share: response.actionId == LocalAlarmService.shareLocationActionId);
    return;
  }

  String type = payload;
  Map<String, dynamic>? data;
  try {
    final decoded = jsonDecode(payload);
    if (decoded is Map) {
      data = Map<String, dynamic>.from(decoded);
      type = (data['type'] as String?) ?? payload;
    }
  } catch (_) {
    // JSON 아니면 type 문자열로 간주 (기존 payload 호환)
  }
  await _handleNotificationTap(type, data: data);
}

/// 대상자 본인의 안부 알림(전달 완료·미전송) 탭 type — 위치 공유([LocationShareService]) 대상.
const _heartbeatTapTypes = {
  'heartbeat_push', 'offline_fallback', 'subject_safety_net',
  'self_care_check', // 나를 위한 안부의 매일 묻는 알림
  'safety_net', 'send_failed', 'gs_deadman',
};

/// 안부 알림 탭이면 위치 공유 표시를 남긴다(2026-12-11 사용자 결정 — 실수로 탭해 위치가 나가지 않게).
/// - 전달 완료 영수증의 **[📍 위치 전달하기] 버튼**([share]) → 확인 없이 바로 보낸다.
/// - 전달 완료 영수증의 **본문 탭**([receipt], iOS는 확장이 넣은 `anbu_receipt` 표시) → 앱만 연다(표시 없음).
/// - 미전송 알림 → 안부 재전송 뒤 물어보고 보낸다(그대로).
/// 날짜(오늘/어제)로 나누지 않는다. iOS 버튼 여부는 AppDelegate가 남긴 표시를 한 번 꺼내 안다 —
/// 같은 탭이 두 경로(AppDelegate 채널·firebase)로 와도 먼저 꺼낸 쪽만 참이고, 나중 쪽은 본문 탭으로
/// 보여 표시를 남기지 않으므로 공유가 덮이지 않는다. 다만 나중 쪽도 **버튼 탭으로 답한다**(방금 공유 표시가
/// 있으면) — 그래야 나중 쪽이 본문 탭처럼 안부 홈으로 화면을 옮기지 않는다.
///
/// 반환값: [📍 위치 전달하기] 버튼 탭이면 true — 호출부는 화면을 옮기지 않고 위치만 보낸다(2026-12-11 사용자 결정).
Future<bool> _noteHeartbeatTap(String type, Map<String, dynamic>? data,
    {bool receipt = false, bool share = false}) async {
  if (!_heartbeatTapTypes.contains(type)) return false;
  // 안부 알림을 눌렀다 = 본인이 괜찮다는 확인이기도 하다(나를 위한 안부). 실제 전송은 홈 컨트롤러가 한다.
  SelfCareService.noteTap();
  final iosReceipt = Platform.isIOS && data?['anbu_receipt'] != null;
  if (iosReceipt) {
    share = await LocalAlarmService.takeIosShareTap();
    if (!share && LocationShareService.sharedRecently) return true; // 같은 버튼 탭의 두 번째 경로
  }
  if (share) {
    LocationShareService.noteTap(share: true);
  } else if (!receipt && !iosReceipt) {
    LocationShareService.noteTap(share: false);
  }
  return share;
}

/// 보호자 알림 탭 type — 알림 목록으로 간다. **이 탭으로 들어왔을 때만** 트레이의 알림을 지운다
/// (2026-12-11 사용자 결정: 알림 목록에서 전부 보게 되니 그때만 지운다. 앱 아이콘·전달 완료 알림·위치 버튼으로
/// 열 때는 보호자 알림을 남긴다 — [LocalAlarmService.clearDeliveredNotifications]).
const _guardianListTapTypes = {
  'alert', 'alert_emergency', 'alert_urgent', 'alert_warning', 'alert_caution',
  'alert_resolved', 'alert_cleared', 'auto_report', 'manual_report',
  'alert_info', 'location_share',
};

/// 보호자 알림 탭으로 들어왔으면 트레이에서 **알림 목록에 있는 알림만** 지운다(영수증·내 미전송·구독 알림은 남긴다).
void _clearTrayIfGuardianTap(String type) {
  if (_guardianListTapTypes.contains(type)) {
    unawaited(LocalAlarmService.clearDeliveredNotifications(guardianTap: true));
  }
}

/// 알림 목록으로 들어가기로 정해졌을 때 트레이의 보호자 알림을 지운다(위와 같은 범위).
void _clearGuardianTray() =>
    unawaited(LocalAlarmService.clearDeliveredNotifications(guardianTap: true));

/// 알림 탭 시 라우팅
///
/// **FCM 푸시 알림**: 대부분 알림 목록(guardianNotifications)으로 이동하며 진입 시
/// 자동 새로고침된다(컨트롤러 onInit/load). 단 **어제 보낸** 알림을 오늘 탭했고 오늘 목록이
/// 비어 있을 것이면 대시보드에 머문다(목록은 기기 시간 오늘 0시 이후만 보여 준다 —
/// [FcmService.shouldOpenNotificationList]). emergency도 지도로 직행하지 않고 알림
/// 목록으로 보낸다 — 지도는 알림 목록의 [🗺️ 위치 보기] 버튼이 유일 진입점이라 뒤로가기
/// 스택/새로고침이 일관되게 유지된다.
/// 예외: 구독 만료/Grace Period(`subscription_*`)는 즉시 [구독하기]/[구독 관리] 액션을
/// 위해 보호자 설정 화면으로 직접 이동한다.
///
/// **로컬 알림**(`gs_deadman`/`safety_net`/`send_failed`): 예정 시각 경과/통신 문제 등
/// 미전송 상황 안내용이라 알림 목록이 아니라 홈(safety_home) 흐름으로 보낸다 — 기존 동작 유지.
/// 안전망 알림 탭 시점의 heartbeat 상태를 FcmService 정적 변수에 미리 캡처한다.
/// [consumeSafetyNetHighlightIfPending] 호출 전에 [SafetyHomeBaseController._sendPendingHeartbeat]가
/// SharedPreferences를 먼저 덮어쓰는 race를 방지하기 위해, 라우팅 직전(탭 처리 단계)에 실행한다.
Future<void> _captureHeartbeatStateForSafetyNet() async {
  try {
    // WorkManager 백그라운드 isolate의 쓰기가 메인 isolate 캐시에 반영되도록 reload.
    // _reloadHeartbeatState()와 동일한 invariant — reload 없이 읽으면 stale 캐시를
    // 볼 수 있어 "이미 @time에 전달됨" 판정이 cross-isolate 케이스에서 빗나간다.
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final tokenDs = TokenLocalDatasource();
    final date = await tokenDs.getLastHeartbeatDate() ?? '';
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    FcmService.pendingAlreadyReported = date == today;
    FcmService.pendingReportedTime = FcmService.pendingAlreadyReported
        ? (await tokenDs.getLastHeartbeatTime() ?? '')
        : '';
  } catch (_) {
    FcmService.pendingAlreadyReported = false;
    FcmService.pendingReportedTime = '';
  }
}

Future<void> _handleNotificationTap(String type,
    {Map<String, dynamic>? data, bool receipt = false, bool share = false}) async {
  final shared =
      await _noteHeartbeatTap(type, data, receipt: receipt, share: share);
  // 보호자 알림의 트레이 정리는 알림 목록으로 가기로 정해졌을 때 한다([FcmService.shouldOpenNotificationList]).
  // 스플래시가 아직 서비스를 준비하는 중(앱을 연 직후 다른 알림을 한 번 더 탭한 경우) —
  // 지금 화면을 옮기면 구독 상태 서비스 등이 등록되기 전이라 화면이 깨진다("SubscriptionService
  // not found", 2026-12-11 에뮬레이터). 콜드 런치 탭과 똑같이 기억만 해 두고 Splash 라우팅이 소비한다.
  if (Get.currentRoute == AppRoutes.splash) {
    if (shared) {
      FcmService.pendingLaunchShare = true; // 위치 버튼 — 화면을 옮기지 않는다
    } else if (type == LocalAlarmService.alarmPayload ||
        type == LocalAlarmService.safetyNetPayload ||
        type == LocalAlarmService.sendFailedPayload) {
      FcmService.pendingLaunchNotificationType = type;
      await _captureHeartbeatStateForSafetyNet();
      FcmService.pendingSafetyNetDialog = true;
    } else {
      FcmService.pendingLaunchFcmType = type;
      FcmService.pendingLaunchFcmSentAt = data?['sent_at']?.toString();
      if (type == 'subject_safety_net' || type == 'heartbeat_push' || type == 'self_care_check') {
        await _captureHeartbeatStateForSafetyNet();
        FcmService.pendingSafetyNetDialog = true;
      }
    }
    return;
  }
  switch (type) {
    // ── FCM 푸시 알림(emergency 포함): 전부 알림 목록으로 (+자동 새로고침) ──
    case 'alert':
    case 'alert_emergency':
    case 'alert_urgent':
    case 'alert_warning':
    case 'alert_caution':
    case 'alert_resolved':
    case 'alert_cleared':
    case 'auto_report':
    case 'manual_report':
    case 'alert_info':
    case 'location_share':
      await _routeToNotifications(data?['sent_at']?.toString());
      break;
    case 'subscription_expired':
    case 'subscription_grace_period':
    case 'trial_ending':
      // 구독 만료(안부 보내기 멈춤 안내 포함)/Grace Period(결제 재시도)/체험 종료 7일·1일 전 알림 — 보호자 설정 화면으로 직접 이동.
      // 사용자가 즉시 [구독하기]/[구독 관리] 버튼으로 결제 수단 갱신 가능.
      _routeToGuardianSettings();
      break;
    case 'trial_ended':
      // 최초 설치 보호자의 무료체험 종료 1회 로컬 알림 탭 → 보호자 설정 화면으로
      // 직접 이동해 즉시 [구독하기] 유도 (subscription_expired와 동일 동선).
      _routeToGuardianSettings();
      break;
    case 'self_care_notice':
      // 나를 위한 안부 — 연락받을 분의 메일 반송·거절, 잠시 멈추기가 끝남. 확인하고 고치는 곳이 수정 화면이다.
      if (Get.currentRoute != AppRoutes.selfCareEdit) {
        unawaited(AppNav.toNamed<void>(AppRoutes.selfCareEdit));
      }
      break;
    case 'heartbeat':
      // 대상자 전용 — 보호자에게 표시되지 않음. 라우팅 없음.
      break;
    case 'heartbeat_push':
    case 'offline_fallback':
    case 'subject_safety_net':
    case 'self_care_check':
    case 'safety_net':
    case 'send_failed':
      // `heartbeat_push`: iOS 예약시각 트리거 푸시. **정상 경로에서는 이 탭이 일어나지
      //   않는다** — Notification Service Extension이 이미 전송을 끝내고 문구를
      //   "전달 완료"로 바꿔 무음으로 내리기 때문이다. 여기로 오는 것은 확장이 실행되지
      //   못했거나(자원 부족) 전송에 실패한 경우이며, 그때는 원본 문구(탭 유도)가 그대로
      //   표시된다 → 기존 안전망과 **똑같이** 처리하면 된다(자동 재전송 + 안내 다이얼로그).
      // ⚠️ 전달 완료 알림의 [📍 위치 전달하기] 버튼은 예외 — 화면을 옮기지 않고 위치만 보낸다(2026-12-11 사용자
      //   결정). 본문 탭은 아래 안부 홈 이동을 그대로 탄다.
      // `offline_fallback`: 망이 없어 푸시가 도착하지 못한 날 발화하는 로컬 알림.
      //   사용자가 통신을 복구하고 탭하면 같은 경로로 그날 안부가 전송된다.
      // `subject_safety_net`: 서버가 미수신 체크(예약시각 +2h) 시 Android 대상자
      //   본인 기기로 보내는 안부유도 FCM 푸시. (버그 있던 Android 일일 로컬 안전망
      //   알림을 대체 — 서버 발송이라 OEM이 worker/로컬알람을 죽인 상황에도 도달.)
      // `safety_net`/`send_failed`: 기존 Android 로컬 알림 — 더 이상 새로 예약되지
      //   않지만(LocalAlarmService.schedule Android no-op), 업그레이드 기기에 남은
      //   잔존 알림이 다음 전송 전에 1회 fire될 수 있어 핸들링을 유지한다.
      // 셋 다 safety_home으로 이동(+포그라운드 전환). 미전송 heartbeat 자동 재전송 +
      // 안내 다이얼로그는 홈/대시보드 컨트롤러 onResumed가 처리한다(플래그 set).
      if (shared) {
        unawaited(LocationShareService.consumePendingTap());
        unawaited(SelfCareService.confirmAfterTap());
        break;
      }
      // 탭 시점 heartbeat 상태를 먼저 캡처 — _sendPendingHeartbeat race 방지.
      await _captureHeartbeatStateForSafetyNet();
      FcmService.pendingSafetyNetDialog = true;
      _routeToSafetyHome();
      // 앱이 이미 앞에 있으면 홈 컨트롤러의 onResumed가 돌지 않는다 — 여기서도 소비를 시도한다.
      unawaited(LocationShareService.consumePendingTap());
      // 나를 위한 안부의 확인도 같다. 복귀로 이미 보내는 중이면 겹쳐 보내지 않는다(한 번만 나간다).
      unawaited(SelfCareService.confirmAfterTap());
      break;
    case 'gs_deadman':
      // iOS G+S 오늘의 안부 확인 메시지 로컬 알림 탭 → 보호자 대시보드 위에 안전코드 페이지 push
      // 이미 안전코드 페이지면 스택 유지 + 컨트롤러가 즉시 미전송 heartbeat 재확인
      // kill 상태 런치에서는 스택에 Dashboard가 없을 수 있어 offNamedUntil predicate가
      // 매칭되지 않고 SafetyCode가 root가 되어 뒤로가기 불가 — offAllNamed(dashboard)로
      // 스택을 재구성한 뒤 SafetyCode를 push해 [dashboard, safetyCode] 구조 보장.
      // Dashboard 바인딩은 permanent이므로 재등록되지 않아 컨트롤러 race 없음.
      // Dashboard가 heartbeat 미전송 체크를 단독 소유하므로 route와 무관하게
      // Dashboard 컨트롤러(permanent)에 위임. 이미 안전코드 페이지면 스택 유지.
      // 탭 시점 heartbeat 상태를 먼저 캡처 — _sendPendingHeartbeat race 방지.
      await _captureHeartbeatStateForSafetyNet();
      FcmService.pendingSafetyNetDialog = true;
      try {
        Get.find<GuardianDashboardController>().refreshAndForceSend();
      } catch (_) {}
      if (Get.currentRoute != AppRoutes.safetyHome) {
        Get.offAllNamed(AppRoutes.guardianDashboard);
        Get.toNamed(AppRoutes.safetyHome,
            arguments: {'role': HomeRole.guardianSubject});
      }
      unawaited(LocationShareService.consumePendingTap());
      break;
    default:
      break;
  }
}

/// 경고/정보 알림 공통 라우팅 — 이미 알림 화면이면 스택 유지하고 목록 갱신,
/// 아니면 알림 화면으로 스택 리셋 (toNamed push 시 dashboard 컨트롤러 중복 이슈 회피)
///
/// 단, 어제 보낸 알림이고 오늘 목록이 비어 있을 것이면 알림 화면 대신 대시보드로 보낸다
/// ([FcmService.shouldOpenNotificationList]) — 빈 화면을 보여 줄 이유가 없다.
/// **알림 화면을 연 채 백그라운드에 있던 경우도 같은 판단을 거친다** — 갱신만 하고 끝내면
/// 자정이 지나 비어 버린 목록에 그대로 머문다(2026-12-14 iOS).
Future<void> _routeToNotifications(String? sentAt) async {
  // 분할 화면(펼친 폴더블): 대시보드를 유지한 채 오른쪽 pane에 연다(셸을 날리지 않는다).
  if (AppNav.paneActive) {
    // 알림 **목록**이 맨 위일 때만 갱신으로 끝낸다. `tab == 2`는 긴급 위치 지도(알림 탭에서 여는 화면)도
    // 포함하므로 그걸로 판단하면, 지도가 위에 열려 있을 때 푸시를 탭해도 목록 화면으로 돌아오지 않는다.
    final topName =
        SplitPaneState.stack.isEmpty ? null : SplitPaneState.stack.last.settings.name;
    if (topName == AppRoutes.guardianNotifications &&
        Get.isRegistered<GuardianNotificationsController>()) {
      _clearGuardianTray(); // 목록이 이미 보인다 — 보호자 알림 정리
      try {
        Get.find<GuardianNotificationsController>().load();
      } catch (_) {}
    } else if (await FcmService.shouldOpenNotificationList(sentAt)) {
      // 판단을 기다리는 사이 사용자가 다른 화면으로 옮겼으면 끌어오지 않는다.
      if (AppNav.paneActive) {
        AppNav.offNamed(AppRoutes.guardianNotifications);
      } else {
        GuardianNotificationsController.dropHandOff();
      }
    }
    // 목록이 비었으면 그대로 둔다 — 분할 화면은 왼쪽에 대시보드가 이미 떠 있다.
    return;
  }
  // 판단에 알림 목록 조회(최대 5초)를 기다릴 수 있다(어제 알림 탭일 때만). 그사이 사용자가 다른 화면으로
  // 옮겼으면 그 화면을 덮지 않는다.
  final routeBefore = Get.currentRoute;
  final open = await FcmService.shouldOpenNotificationList(sentAt);
  if (Get.currentRoute != routeBefore) {
    GuardianNotificationsController.dropHandOff();
    return;
  }
  if (open) {
    if (routeBefore == AppRoutes.guardianNotifications) {
      // 이미 알림 화면 — 스택을 유지하고 목록만 갱신한다.
      try {
        Get.find<GuardianNotificationsController>().load();
      } catch (_) {}
    } else {
      Get.offAllNamed(AppRoutes.guardianNotifications);
    }
  } else if (Get.currentRoute != AppRoutes.guardianDashboard) {
    // 오늘 알림이 없다 — 대상자의 지금 상태를 보여 주는 대시보드로 (gs_deadman과 같은 스택 재구성).
    Get.offAllNamed(AppRoutes.guardianDashboard);
  }
}

/// 구독 만료/Grace Period 알림 라우팅 — 보호자 설정 화면으로 직접 이동해
/// 사용자가 즉시 [구독하기]/[구독 관리] 액션을 실행하도록 유도.
/// permanent로 등록된 GuardianSettingsController는 진입 시 onInit/onResumed에서
/// _loadSubscription을 호출하므로 별도 refresh 호출 불필요.
void _routeToGuardianSettings() {
  if (AppNav.paneActive) {
    if (SplitPaneState.tab != 3) AppNav.offNamed(AppRoutes.guardianSettings);
    return;
  }
  if (Get.currentRoute != AppRoutes.guardianSettings) {
    Get.offAllNamed(AppRoutes.guardianSettings);
  }
}

/// 미전송 안내 로컬 알림(`safety_net`/`send_failed`) 탭 → safety_home으로 이동.
/// 순수 대상자(S)는 safety_home이 유일 홈, G+S 보호자는 대시보드를 base로 두고
/// safety_home을 push한다(gs_deadman과 동일 스택 구조 → 뒤로가기 시 대시보드 복귀).
/// 이미 safety_home이면 스택 유지. 역할 구분은 GuardianDashboardController(보호자
/// 전용, permanent) 등록 여부로 판정한다(순수 대상자는 미등록).
void _routeToSafetyHome() {
  if (Get.currentRoute == AppRoutes.safetyHome) return;
  try {
    Get.find<GuardianDashboardController>();
    // 보호자(G+S) — 대시보드 base + safety_home push
    Get.offAllNamed(AppRoutes.guardianDashboard);
    Get.toNamed(AppRoutes.safetyHome,
        arguments: {'role': HomeRole.guardianSubject});
  } catch (_) {
    // 순수 대상자(S) — safety_home이 유일 홈
    Get.offAllNamed(AppRoutes.safetyHome,
        arguments: {'role': HomeRole.subject});
  }
}

/// FCM 푸시 알림 서비스
/// - 토큰 발급 및 갱신 관리
/// - 포그라운드: flutter_local_notifications로 시스템 알림 표시
/// - 백그라운드/종료: 시스템 알림 자동 표시
/// - 알림 탭 시 라우팅
class FcmService extends GetxService {
  /// kill 상태에서 로컬 알림 탭으로 런치된 경우의 payload 캐시
  /// SplashController가 라우팅 완료 후 소비 — addPostFrameCallback 경로는
  /// Splash의 offNamed와 race를 일으켜 최종 스택에서 safetyCode가 날아감
  static String? pendingLaunchNotificationType;

  /// kill 상태에서 FCM 푸시 알림 탭으로 런치된 경우의 type 캐시
  /// SplashController가 dashboard 라우팅 완료 후 소비 — addPostFrameCallback 경로는
  /// Splash의 2초 delay/버전체크보다 먼저 fire되어 알림 페이지로 갔다가
  /// 뒤늦은 offNamed(dashboard)가 덮어쓰는 bounce 문제가 있음
  static String? pendingLaunchFcmType;

  /// [pendingLaunchFcmType]과 같은 푸시의 서버 발송 시각(`sent_at`, UTC epoch 초 문자열).
  /// 어제 보낸 알림을 오늘 탭했는지 가려 빈 알림 페이지로 보내지 않는 데 쓴다([shouldOpenNotificationList]).
  static String? pendingLaunchFcmSentAt;

  /// 보호자 알림 탭 → 알림 목록으로 보낼 것인가.
  ///
  /// 알림 목록은 기기 시간 기준 **오늘 0시 이후** 알림만 보여 준다(서버 `GET /notifications`).
  /// 그래서 어제 온 알림을 알림창에 두었다가 오늘 탭하면 그 알림은 목록에 없다.
  /// - 오늘 보낸 알림이면 그대로 목록으로(서버 조회 없음).
  /// - 어제 이전이거나 발송 시각을 모르면 **알림 목록을 실제로 조회해** 화면에 보일 카드가 있을 때만 목록으로.
  ///   받은 목록은 알림 화면에 넘겨 다시 조회하지 않는다([GuardianNotificationsController.handOff]).
  /// - 조회 실패·5초 초과(통신 없음 등)면 **대시보드** — 그때는 알림 화면도 목록을 받지 못해 빈 화면이 된다.
  /// - 트레이의 보호자 알림은 **true일 때만** 지운다(알림 목록으로 들어갈 때만 지운다는 2026-12-11 규칙) —
  ///   대시보드에 머물면 알림창에 그대로 남는다.
  ///   오늘 온 알림(오늘 긴급 포함)은 위에서 조회 없이 목록으로 가므로 이 판단에 걸리지 않는다.
  ///
  /// ⚠️ 2026-12-30: 예전에는 `/subjects`의 last_seen·경고 상태로 **짐작**했는데, 어제부터 이어진 경고만 있는
  ///    날(경고 알림은 자정에 목록에서 지워진다)에 빈 알림 화면으로 갔다. 짐작으로 되돌리지 말 것.
  static Future<bool> shouldOpenNotificationList(String? sentAt) async {
    final epoch = int.tryParse(sentAt ?? '');
    if (epoch != null) {
      final sent = DateTime.fromMillisecondsSinceEpoch(epoch * 1000);
      final now = DateTime.now();
      if (sent.year == now.year && sent.month == now.month && sent.day == now.day) {
        // 앞선 판단이 넘겨 두고 쓰지 않은 목록이 있으면 버린다 — 알림 화면이 새로 조회하게.
        GuardianNotificationsController.dropHandOff();
        _clearGuardianTray();
        return true;
      }
    }
    // 구독 만료 — 알림 화면은 목록을 비워 보여 준다(GuardianNotificationsController.load).
    if (Get.isRegistered<SubscriptionService>() &&
        !Get.find<SubscriptionService>().isActive.value) {
      return false;
    }
    try {
      final list = await GetNotificationsUseCase(NotificationRepositoryImpl(
        NotificationRemoteDatasource(TokenLocalDatasource()),
        NicknameLocalDatasource(),
      ))()
          .timeout(const Duration(seconds: 5));
      if (GuardianNotificationsController.visibleOf(list).isEmpty) return false;
      GuardianNotificationsController.handOff(list);
      _clearGuardianTray();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 안부 홈으로 가는 알림(영수증·미전송 안내·실패 알림 등) 탭으로 진입했음을 나타내는 플래그.
  /// holding controller(`SubjectHomeController` / `GuardianDashboardController`)가
  /// heartbeat 자동 재전송을 마친 뒤 [consumeSafetyNetHighlightIfPending]으로 카드 강조를 1회 요청하고
  /// false로 리셋한다. (이름의 Dialog는 옛 다이얼로그 시절 이름 — 참조처가 많아 유지)
  static bool pendingSafetyNetDialog = false;

  /// 꺼져 있던 앱을 전달 완료 알림의 [📍 위치 전달하기] 버튼으로 열었는가 — 화면은 옮기지 않지만
  /// 알림 탭 런치로는 센다(Splash 버전 체크 생략 판정). 위치는 홈 컨트롤러가 안부 재확인 뒤 보낸다.
  static bool pendingLaunchShare = false;

  /// 안전망 알림 탭 시점의 heartbeat 전송 여부 (true = 탭 전에 이미 전송됨).
  /// [_captureHeartbeatStateForSafetyNet]에서 설정(예전 다이얼로그 문구 분기용 — 지금은 쓰지 않는다).
  static bool pendingAlreadyReported = false;

  /// 안전망 알림 탭 시점의 마지막 heartbeat 전송 시각 (탭 전 이미 전송된 경우만 유효).
  static String pendingReportedTime = '';

  /// 안부 홈으로 가는 알림을 탭해 들어왔을 때 **카드 강조를 한 번** 요청한다(다이얼로그 없음).
  /// S 모드(Android)와 G+S 모드(Android/iOS) 양쪽에서 전송 처리가 끝난 뒤 호출.
  ///
  /// ⚠️ 2026-12-01 사용자 결정: 예전의 "안부 전달 완료" 다이얼로그(①이미 보냄 / ②방금 보냄)를
  /// **모두 없앴다** — 안부 홈의 상태 카드가 같은 정보를 보여 주므로 확인 버튼을 한 번 더 누르게
  /// 하던 단계였다. 실패(③)도 다이얼로그 없이 카드 흔들림 + 기존 "전송 실패" 알림으로 알린다.
  /// 다이얼로그를 되살리지 말 것.
  ///
  /// [ok]: 정상 계열(보냄·이미 보냄·예약시각 전 대기) → 튀어오름. false = 보내야 했는데 실패 → 흔들림.
  /// 호출부는 `isReportedToday || isScheduleInFuture`를 넘긴다 — 예약시각 전(어제 영수증을 아침에
  /// 탭)은 실패가 아니라 대기다.
  static void consumeSafetyNetHighlightIfPending({required bool ok}) {
    if (!pendingSafetyNetDialog) return;
    pendingSafetyNetDialog = false;
    SafetyCardHighlight.post(ok: ok);
  }

  final _messaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  /// Android 알림 채널 (시스템 설정 > 앱 > 알림에 이 이름/설명이 그대로 노출된다)
  ///
  /// ⚠️ **const로 되돌리지 말 것.** 과거 `static const`에 한국어 리터럴이 박혀 있어
  /// 20개 언어 사용자 전원이 시스템 알림 설정에서 `안부 알림`을 봤다. const는 컴파일
  /// 시점에 값이 정해져야 하므로 `.tr`을 쓸 수 없다 — 그래서 getter여야 한다.
  ///
  /// `.tr`이 여기서 동작하는 이유: 이 채널을 만드는 `_setupLocalNotifications`는
  /// `FcmService().init()`을 거쳐 `SplashController`에서 호출되고, Splash는 이미
  /// GetMaterialApp 하위 라우트라 번역이 로드된 상태다.
  ///
  /// **기존 설치도 고쳐진다**: `AndroidFlutterLocalNotificationsPlugin
  /// .createNotificationChannel()`은 플러그인의 `canCreateNotificationChannel`
  /// 게이트를 거치지 않고 `setupNotificationChannel`을 무조건 실행하며, Android는
  /// 기존 채널의 **이름과 설명 갱신을 허용**한다(로케일 변경에 대응하라고 열어 둔 경로).
  /// 앱을 켤 때마다 현재 언어로 다시 써지므로 기기 언어를 바꿔도 따라온다.
  /// (importance·소리·진동은 생성 후 사용자 소유라 갱신되지 않는다 — 의도된 동작)
  ///
  /// 이름은 `LocalAlarmService`와 **같은 키(`noti_channel_name`)** 를 쓴다. 그쪽은
  /// `AndroidNotificationDetails`에 채널명을 넘기지만 플러그인이 "채널 없을 때만
  /// 생성"이라 기존 채널에는 영향이 없다. 그래도 키가 갈리면 최초 생성 주체가
  /// 누구냐에 따라 이름이 달라지므로 하나로 맞춘다.
  static AndroidNotificationChannel get _androidChannel =>
      AndroidNotificationChannel(
        'anbu_alerts',
        'noti_channel_name'.tr,
        description: 'local_notification_channel_desc'.tr,
        importance: Importance.high,
      );

  /// FCM 토큰
  final _token = Rxn<String>();
  String? get token => _token.value;

  /// 서버 `devices.timezone`에 마지막으로 **성공적으로** 반영한 기기 시간대.
  /// 포그라운드 복귀 때 현재 시간대가 이 값과 다르면 토큰 갱신 요청을 다시 보낸다
  /// ([_syncTimezoneIfChanged]). 전송이 실패하면 갱신하지 않으므로 다음 복귀에서 재시도된다.
  String? _lastSyncedTimezone;

  /// iOS APNs 권한 요청 + FCM 토큰 재발급
  /// PermissionController에서 알림 권한 허용 후 호출
  Future<void> requestIosPermission() async {
    if (!Platform.isIOS) return;
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[FCM] iOS 알림 권한 상태: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // APNs 토큰이 준비될 때까지 대기 (최대 5초)
        String? apnsToken;
        for (int i = 0; i < 10; i++) {
          apnsToken = await _messaging.getAPNSToken();
          if (apnsToken != null) break;
          await Future.delayed(const Duration(milliseconds: 500));
        }
        debugPrint('[FCM] APNs 토큰: ${apnsToken != null ? '${apnsToken.substring(0, 20)}...' : 'null'}');

        if (apnsToken != null) {
          await _getToken();
        } else {
          debugPrint('[FCM] APNs 토큰 미발급 — FCM 토큰 발급 불가');
        }
      } else {
        debugPrint('[FCM] iOS 알림 권한 거부됨');
      }
    } catch (e) {
      debugPrint('[FCM] iOS 권한 요청 실패: $e');
    }
  }

  /// 초기화
  Future<FcmService> init() async {
    // 로컬 알림 초기화
    await _initLocalNotifications();

    // FCM 토큰 발급
    // iOS: 권한이 이미 허용된 경우 토큰 발급 시도 (미허용이면 조용히 실패)
    //      최초 권한 요청은 PermissionPage → requestIosPermission()에서 처리
    await _getToken();

    // 토큰 갱신 리스너
    _messaging.onTokenRefresh.listen((newToken) {
      _token.value = newToken;
      _sendTokenToServer(newToken);
    });

    // iOS 포그라운드 알림 표시 설정
    try {
      await _messaging
          .setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          )
          .timeout(const Duration(seconds: 3));
    } catch (_) {}

    // 포그라운드 메시지 수신
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // iOS: AppDelegate에서 MethodChannel로 전달받아 대시보드 갱신 + 알림 탭 라우팅
    if (Platform.isIOS) {
      const channel = MethodChannel('kr.co.anbucheck/fcm');
      channel.setMethodCallHandler((call) async {
        if (call.method == 'onForegroundMessage') {
          debugPrint('[FCM] iOS 포그라운드 알림 수신 → 대시보드 갱신');
          try {
            Get.find<GuardianSubjectService>().refresh();
          } catch (_) {}
        } else if (call.method == 'onNotificationTap') {
          // AppDelegate가 JSON 문자열(`{"type":..., "lat":...}`)을 보내는 신형 경로와,
          // 기존 type 문자열만 보내는 구형 경로를 모두 수용
          final raw = call.arguments?.toString() ?? '';
          debugPrint('[FCM] iOS 알림 탭: $raw');
          String type = raw;
          Map<String, dynamic>? data;
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map) {
              data = Map<String, dynamic>.from(decoded);
              type = (data['type'] as String?) ?? raw;
            }
          } catch (_) {}
          // kill 상태 런치 시: Splash가 아직 라우팅 전 → pendingLaunchFcmType에 캐시,
          // SplashController가 guardianDashboard 이동 후 소비.
          // 즉시 라우팅하면 Splash의 offNamed(guardianDashboard)가 알림 페이지를
          // 덮어쓰는 bounce가 발생하므로 getInitialMessage 경로와 동일하게 처리.
          if (Get.currentRoute == AppRoutes.splash) {
            // 위치 공유 표시만 남긴다 — 홈 컨트롤러가 안부 재확인 뒤 소비한다.
            if (await _noteHeartbeatTap(type, data)) {
              pendingLaunchShare = true; // 버튼 — 화면을 옮기지 않는다
            } else {
              pendingLaunchFcmType = type;
              pendingLaunchFcmSentAt = data?['sent_at']?.toString();
              // 트레이 정리는 Splash가 알림 목록으로 보낼 때(shouldOpenNotificationList).
              if (type == 'heartbeat_push') {
                // 전달 완료 알림 본문 탭(또는 확장이 못 돈 원본) — Splash가 안부 홈을 올린다.
                await _captureHeartbeatStateForSafetyNet();
                pendingSafetyNetDialog = true;
              }
            }
          } else {
            await _handleNotificationTap(type, data: data);
          }
        }
      });
    }

    // 백그라운드에서 알림 탭하여 앱 열기
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    // 앱 종료 상태에서 FCM 푸시 알림 탭하여 앱 열기
    // addPostFrameCallback 경로는 Splash의 delay/버전체크보다 먼저 fire되어
    // 알림 페이지로 갔다가 뒤늦은 offNamed(dashboard)가 덮어쓰는 bounce가 발생
    // → type만 캐시하고 SplashController가 dashboard 이동 직후 소비
    try {
      final initialMessage = await _messaging
          .getInitialMessage()
          .timeout(const Duration(seconds: 3));
      if (initialMessage != null) {
        final type = initialMessage.data['type']?.toString() ?? '';
        if (type.isNotEmpty &&
            await _noteHeartbeatTap(
                type, Map<String, dynamic>.from(initialMessage.data))) {
          pendingLaunchShare = true; // 영수증 버튼 — 화면을 옮기지 않는다
        } else if (type.isNotEmpty) {
          pendingLaunchFcmType = type;
          pendingLaunchFcmSentAt = initialMessage.data['sent_at']?.toString();
          // 트레이 정리는 Splash가 알림 목록으로 보낼 때(shouldOpenNotificationList).
          // subject_safety_net kill 런치 — 로컬 알림 kill 런치(아래 블록)와 동일하게
          // 탭 시점 heartbeat 상태를 캡처하고 다이얼로그 플래그를 설정한다.
          // 캡처 없이 pendingSafetyNetDialog만 true로 두면 pendingAlreadyReported가
          // false(기본값)로 남아, 이미 전송된 경우에도 "방금 전달됨"이 표시되는 버그.
          // · G+S 경로: SplashController가 pendingSafetyNetDialog를 다시 set하나 무해.
          // · 순수 S 경로: subject 분기는 pendingLaunchFcmType을 처리하지 않으므로
          //   여기서 설정하지 않으면 다이얼로그가 아예 뜨지 않는다.
          if (type == 'subject_safety_net' || type == 'heartbeat_push' || type == 'self_care_check') {
            await _captureHeartbeatStateForSafetyNet();
            pendingSafetyNetDialog = true;
          }
        }
      }
    } catch (_) {}

    // 앱 종료 상태에서 로컬 알림 탭하여 앱 열기
    // addPostFrameCallback 경로는 Splash의 라우팅과 race를 일으켜 최종 스택에서
    // safetyCode가 날아가는 문제가 있어, payload만 캐시하고 SplashController가 소비
    try {
      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails != null &&
          launchDetails.didNotificationLaunchApp &&
          launchDetails.notificationResponse != null) {
        final launchResponse = launchDetails.notificationResponse!;
        var payload = launchResponse.payload;
        if (payload != null && payload.isNotEmpty) {
          // Android 영수증 — 기존 안전망 경로(safety_net)로 바꿔 캐시한다. 위치는 버튼일 때만.
          final isReceipt = LocalAlarmService.isReceiptTap(payload);
          if (isReceipt) payload = LocalAlarmService.safetyNetPayload;
          final shared = await _noteHeartbeatTap(payload, null,
              receipt: isReceipt,
              share: isReceipt &&
                  launchResponse.actionId ==
                      LocalAlarmService.shareLocationActionId);
          // 영수증 버튼 — 화면을 옮기지 않고 위치만 보낸다(안부 홈 이동·카드 강조 없음).
          if (shared) {
            pendingLaunchShare = true;
            payload = null;
          } else {
            // 앱이 앞에 있을 때 받아 로컬로 띄운 보호자 알림(JSON payload)을 꺼진 뒤 탭한 경우.
            try {
              final decoded = jsonDecode(payload);
              if (decoded is Map) _clearTrayIfGuardianTap('${decoded['type']}');
            } catch (_) {}
          }
          pendingLaunchNotificationType = payload;
          // kill 상태 런치 — 일일 안전망 알림 또는 retry 3회 실패 알림이면
          // 홈 컨트롤러가 진입 시 안내 다이얼로그를 띄우도록 플래그 설정
          if (payload == LocalAlarmService.alarmPayload ||
              payload == LocalAlarmService.safetyNetPayload ||
              payload == LocalAlarmService.sendFailedPayload) {
            await _captureHeartbeatStateForSafetyNet();
            pendingSafetyNetDialog = true;
          }
        }
      }
    } catch (_) {}

    // Android FCM v2 알림(Kotlin `AnbuMessagingService`가 직접 게시한 영수증·원본) 탭.
    // FlutterFire가 만든 알림이 아니라 getInitialMessage/onMessageOpenedApp로 오지 않는다 —
    // MainActivity가 intent extra로 받은 타입(`subject_safety_net`)을 이 채널로 넘긴다.
    // 콜드 스타트는 위 getInitialMessage 블록과 **똑같이** 캐시하고, 앱이 살아 있으면 즉시 라우팅한다.
    if (Platform.isAndroid) {
      const v2Tap = MethodChannel('anbucheck/v2_tap');
      try {
        var type = await v2Tap.invokeMethod<String>('takeLaunchTap');
        // v2 영수증(Kotlin 본문 `receipt_<날짜>`, 버튼 `receipt_share_<날짜>`) — 기존 경로(subject_safety_net)로
        // 바꾼다. 위치는 버튼일 때만 보낸다.
        final isReceipt = LocalAlarmService.isReceiptTap(type);
        final share = LocalAlarmService.isReceiptShareTap(type);
        if (isReceipt) type = 'subject_safety_net';
        if (type != null &&
            type.isNotEmpty &&
            await _noteHeartbeatTap(type, null,
                receipt: isReceipt, share: share)) {
          pendingLaunchShare = true; // 영수증 버튼 — 화면을 옮기지 않는다
        } else if (type != null && type.isNotEmpty) {
          pendingLaunchFcmType = type;
          pendingLaunchFcmSentAt = null;
          if (type == 'subject_safety_net' || type == 'self_care_check') {
            await _captureHeartbeatStateForSafetyNet();
            pendingSafetyNetDialog = true;
          }
        }
      } catch (_) {}
      v2Tap.setMethodCallHandler((call) async {
        if (call.method == 'onTap' && call.arguments is String) {
          debugPrint('[FCM] v2 알림 탭: ${call.arguments}');
          final tapType = call.arguments as String;
          if (LocalAlarmService.isReceiptTap(tapType)) {
            await _handleNotificationTap('subject_safety_net',
                receipt: true,
                share: LocalAlarmService.isReceiptShareTap(tapType));
          } else {
            await _handleNotificationTap(tapType);
          }
        }
      });
    }

    // 포그라운드 진입 시 트레이 정리 — **보호자 알림은 지우지 않는다**(2026-12-11 사용자 결정).
    // 보호자 알림(걸음수·활동량·경고 등)은 그 알림을 탭해 알림 목록으로 들어갈 때만 지운다
    // ([_clearTrayIfGuardianTap]) — 목록에서 전부 보게 되니 그때만. 앱 아이콘·전달 완료 알림 본문·
    // [📍 위치 전달하기] 버튼으로 열 때는 남긴다. 내 안부 미전송 알림·영수증·구독 알림은 여기서 지우지 않는다
    // (여기서는 iOS 배지만 0으로 — Android 미전송 칸은 전송 성공 경로 `cancelSubjectSafetyNet`이 지운다).
    // 표시 중인 알림만 제거하며 예약(pending)은 건드리지 않는다 —
    // 상세 불변 규칙은 LocalAlarmService.clearDeliveredNotifications 참조.
    // AppLifecycleListener는 생성 시 WidgetsBinding에 옵저버로 자기 등록되므로
    // 참조를 보관하지 않아도 유지된다. FcmService는 앱 수명 내내 살아있어 해제 불필요.
    AppLifecycleListener(
      onResume: () {
        LocalAlarmService.clearDeliveredNotifications();
        _syncTimezoneIfChanged();
        // 지난 걸음수 채우기 — 포그라운드 진입마다 시도하되 서비스가 하루 1회로 거른다.
        // 알림 탭으로 살아 있던 앱이 앞으로 나오는 경우도 이 경로다.
        unawaited(StepBackfillService.runIfDue());
      },
    );
    await LocalAlarmService.clearDeliveredNotifications();
    // 콜드 스타트(꺼져 있던 앱을 알림 탭으로 연 경우 포함). Splash를 막지 않게 기다리지 않는다.
    unawaited(StepBackfillService.runIfDue());

    return this;
  }

  /// 로컬 알림 플러그인 초기화
  Future<void> _initLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    // iOS 권한은 firebase_messaging에서 관리 — 여기서 요청하면 delegate 충돌
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _localNotifications.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
      onDidReceiveNotificationResponse: onDidReceiveNotificationResponse,
    );

    // iOS: 로컬 안전망 알림용 플러그인 공유
    LocalAlarmService.setPlugin(_localNotifications);

    // Android: 알림 채널 생성
    if (Platform.isAndroid) {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_androidChannel);
    }
  }

  /// FCM 토큰 가져오기
  Future<void> _getToken() async {
    try {
      // iOS: APNs 토큰이 있어야 FCM 토큰 발급 가능
      if (Platform.isIOS) {
        final apnsToken = await _messaging.getAPNSToken();
        debugPrint('[FCM] APNs 토큰 확인: ${apnsToken != null ? '있음' : 'null'}');
        if (apnsToken == null) {
          debugPrint('[FCM] APNs 토큰 없음 — FCM 토큰 발급 건너뜀');
          return;
        }
      }

      final fcmToken = await _messaging.getToken();
      _token.value = fcmToken;
      debugPrint('[FCM] 토큰: $fcmToken');

      if (fcmToken != null) {
        _sendTokenToServer(fcmToken);
      }
    } catch (e) {
      debugPrint('[FCM] 토큰 발급 실패: $e');
    }
  }

  /// 포그라운드 복귀 시 기기 시간대가 서버 반영값과 달라졌으면 다시 보낸다 — 해외 여행·이주.
  ///
  /// 콜드 스타트는 [init]의 [_getToken]이 이미 시간대를 실어 보내므로, 여기서는 **앱이
  /// 살아 있는 채** 시간대가 바뀐 경우만 잡는다. 대상자는 heartbeat에도 시간대가 실리지만,
  /// 보호자는 heartbeat를 보내지 않아 이 경로가 방해금지(DND) 시간대를 갱신하는 수단이다.
  /// iOS에서 서쪽으로 이동하면 확장의 정시 전송이 "예약시각 전"으로 막히므로, 앱을 여는
  /// 것이 가장 빠른 복구 경로이기도 하다(PRD-FrontEnd §2.2.3).
  ///
  /// fire-and-forget이며 throw하지 않는다([_getToken]·[_sendTokenToServer]가 삼킨다).
  Future<void> _syncTimezoneIfChanged() async {
    final tzName = await DeviceTimezone.refresh();
    if (tzName == null || tzName == _lastSyncedTimezone) return;
    await _getToken();
  }

  /// 서버에 FCM 토큰 전송 — device_token이 없으면(등록 전) 건너뜀
  Future<void> _sendTokenToServer(String fcmToken) async {
    try {
      final deviceToken = await TokenLocalDatasource().getDeviceToken();
      if (deviceToken == null) return;
      // 요청에 실린 값과 같은 시점의 값을 기록한다(전송 중 복귀로 바뀌어도 어긋나지 않게).
      final sentTimezone = DeviceTimezone.current;
      await DeviceRemoteDatasource().updateFcmToken(deviceToken, fcmToken);
      if (sentTimezone != null) _lastSyncedTimezone = sentTimezone;
      debugPrint('[FCM] 서버 토큰 갱신 완료');
    } catch (e) {
      debugPrint('[FCM] 서버 토큰 갱신 실패: $e');
    }
  }

  /// 포그라운드 메시지 처리
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    debugPrint('[FCM] 포그라운드 메시지: ${message.data['type']}');

    final notification = message.notification;
    if (notification == null) return;

    // 대상자별 그룹화 키 — subject_user_id 우선, 없으면 invite_code, 둘 다 없으면 'default'.
    // subject_safety_net은 전용 태그를 사용해야 cancelSubjectSafetyNet()과 일치한다
    // (서버가 설정하는 AndroidNotification.tag와 동일하게 유지).
    final type = message.data['type']?.toString() ?? '';
    final isUnsent = type == 'subject_safety_net' || type == 'self_care_check';
    // 연결 해제 알림은 서버와 같은 `anbu_withdrawn_<코드>` — 트레이 정리(`anbu_subject_` 접두사)에 지워지지 않고
    // 보호자가 직접 지울 때까지 남는다(알림 목록에 없는 알림이다).
    final groupKey = isUnsent
        ? LocalAlarmService.unsentTag
        : type == 'subject_withdrawn'
            ? 'anbu_withdrawn_${message.data['invite_code'] ?? ''}'
            : 'anbu_subject_${message.data['subject_user_id'] ?? message.data['invite_code'] ?? 'default'}';

    // 시스템 알림 표시
    // payload는 type + 부가 데이터(lat/lng 등)를 JSON 문자열로 저장해,
    // 탭 시 onDidReceiveNotificationResponse에서 파싱 후 라우팅 분기에 사용
    final payloadJson = jsonEncode(Map<String, dynamic>.from(message.data));
    // _androidChannel은 getter라 접근할 때마다 객체를 새로 만든다 — 한 번만 읽는다
    final channel = _androidChannel;
    _localNotifications.show(
      // 미전송 알림은 Android 미전송 칸(태그+ID 0)에 — 전송 실패·v2 실패 알림과 덮어써 하나만 남는다.
      id: isUnsent ? LocalAlarmService.unsentId : message.hashCode,
      title: notification.title ?? 'app_name'.tr,
      body: notification.body ?? '',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          groupKey: groupKey,
          tag: groupKey,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          threadIdentifier: groupKey,
        ),
      ),
      payload: payloadJson,
    );

    _refreshSubjectsIfNeeded(message.data['type']);
  }

  /// 알림 탭하여 앱 열기 처리 (백그라운드에서 탭 시 FCM 플러그인이 전달)
  Future<void> _handleMessageOpenedApp(RemoteMessage message) async {
    debugPrint('[FCM] 알림 탭: ${message.data}');
    final type = message.data['type']?.toString() ?? '';
    await _handleNotificationTap(type,
        data: Map<String, dynamic>.from(message.data));
  }

  /// 보호자 알림 수신 시 GuardianSubjectService 강제 갱신
  /// → ever()로 등록된 GuardianDashboardController가 자동 반응
  void _refreshSubjectsIfNeeded(String? type) {
    const guardianTypes = {
      'auto_report', 'manual_report', 'alert_resolved', 'alert_cleared',
      'alert_info', 'alert_caution', 'alert_warning', 'alert_urgent',
      'alert_emergency',
    };
    if (!guardianTypes.contains(type)) return;
    try {
      Get.find<GuardianSubjectService>().refresh();
    } catch (_) {}
  }

/// 특정 토픽 구독 (대상자별 알림 채널)
  Future<void> subscribeToTopic(String topic) async {
    await _messaging.subscribeToTopic(topic);
    debugPrint('[FCM] 토픽 구독: $topic');
  }

  /// 토픽 구독 해제
  Future<void> unsubscribeFromTopic(String topic) async {
    await _messaging.unsubscribeFromTopic(topic);
    debugPrint('[FCM] 토픽 구독 해제: $topic');
  }
}
