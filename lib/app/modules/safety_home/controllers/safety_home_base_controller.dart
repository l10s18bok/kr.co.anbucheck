import 'package:anbucheck/app/core/utils/label_separator.dart';
import 'dart:async';
import 'dart:io';

import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/mixins/heartbeat_schedule_mixin.dart';
import 'package:anbucheck/app/core/services/heartbeat_service.dart';
import 'package:anbucheck/app/core/services/heartbeat_worker_service.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/stability_service.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/utils/extensions.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/emergency_remote_datasource.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_actions.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/utils/no_receiver_store.dart';

/// 안전 홈 페이지 공통 부모 컨트롤러 (abstract)
///
/// S 모드(`SubjectHomeController`)와 G+S 모드(`GuardianSafetyCodeController`)가 공유하는
/// invite_code 표시·heartbeat 스케줄·권한·배터리·네트워크·수동 보고·긴급 요청 로직을 담는다.
///
/// **책임 비대칭 (중요)**:
/// - S 자식은 `lastHeartbeatDate/Time`을 자기 Rx로 단독 소유
/// - G+S 자식은 `GuardianDashboardController`의 Rx에 위임 (Dashboard가 heartbeat
///   자동 재전송 단독 소유)
///
/// **Template Method 패턴 hook**:
/// - [onAfterLoad] — `onInit`의 `loadStatus()` 후 호출 (S=heartbeat 미전송 체크,
///   G+S=noop)
/// - [onResumedRoleSpecific] — `onResumed`의 스케줄 재로드 후 호출
/// - [onHeartbeatSent] — `reportNow` 성공 후 / 보류 큐 전송 후 상태 재로드 hook
abstract class SafetyHomeBaseController extends BaseController
    with HeartbeatScheduleMixin {
  /// 역할 — 자식이 final로 노출
  HomeRole get role;

  // ── 추상 hook (자식 구현) ──────────────────────────────────────────

  /// `onInit`에서 `loadStatus()` 완료 후 호출.
  /// S=heartbeat 미전송 체크, G+S=noop.
  @protected
  Future<void> onAfterLoad();

  /// `onResumed`에서 스케줄 로컬 재로드 후 호출.
  /// S=heartbeat 미전송 체크, G+S=noop (Dashboard가 단독 소유).
  @protected
  Future<void> onResumedRoleSpecific();

  /// 수동 보고/보류 큐 전송 성공 후 호출 — 상태 재로드 hook.
  /// S=자기 Rx 재로드, G+S=Dashboard.reloadHeartbeatState() 위임.
  /// 호출처에서 try/catch로 감싸 swallow되므로 throw해도 사용자 흐름은 막히지 않음.
  @protected
  Future<void> onHeartbeatSent();

  // ── heartbeat 보고 상태 (자식 구현) ───────────────────────────────────
  // ※ 반응성 주의: G+S 자식은 `Dashboard.lastHeartbeatDate` getter를 그대로 노출하며,
  //   getter 내부의 `.value` 접근이 Obx 의존성을 등록한다. **로컬 변수에 캐시하지 말 것.**
  String get lastHeartbeatDate;
  String get lastHeartbeatTime;
  bool get isReportedToday;

  // ── 공통 Rx ────────────────────────────────────────────────────────

  final _inviteCode = ''.obs;
  String get inviteCode => _inviteCode.value;

  /// 연결된 보호자 수 (서버 device/me의 guardian_count). 헤더 배지에 쓴다.
  final guardianCount = 0.obs;

  /// 지금 알림을 받을 수 있는 보호자 수(무료 체험·구독 중). null = 서버가 알려 주지 않음 → 연결된 수로 판단.
  /// 여기서 보는 것은 **보호자들의** 구독이다. 이 기기 주인의 구독 상태로는 막지 않는다.
  final reachableGuardianCount = RxnInt();
  final _countLoaded = false.obs;

  final selfCare = Get.find<SelfCareService>();

  /// 안전 보고·긴급 버튼을 어떻게 보일지
  SafetyHomeActions get actions => SafetyHomeActions.of(
        guardianCount: _countLoaded.value ? guardianCount.value : null,
        reachableCount: reachableGuardianCount.value,
        selfCareInUse: selfCare.isInUse,
        selfCareHasContacts: !(selfCare.entity.value?.isSolo ?? true),
      );

  /// 긴급 창에 적을 보호자 수
  int get receivingGuardians => reachableGuardianCount.value ?? guardianCount.value;

  /// 긴급 요청을 연락받을 분께도 보낼 수 있는가(둘 다 쓰는 사람만 받을 사람을 고른다)
  bool get canAlsoNotifyContact => selfCare.entity.value?.canSendMessage ?? false;

  void _applyGuardianCounts(Map<String, dynamic> data) {
    guardianCount.value = data['guardian_count'] as int? ?? 0;
    reachableGuardianCount.value = data['reachable_guardian_count'] as int?;
    _countLoaded.value = true;
  }

  /// 대시보드가 넘겨준 값이 "받을 보호자 없음"이면 서버에 한 번 더 확인한다 — 그 사이 보호자가 연결하거나
  /// 다시 구독했는데 버튼이 꺼진 채로 남지 않게 한다.
  Future<void> _recheckGuardianCounts() async {
    final token = await tokenDs.getDeviceToken();
    if (token == null) return;
    try {
      _applyGuardianCounts(await DeviceRemoteDatasource().getMyDevice(token));
    } catch (_) {}
  }

  final notificationGranted = false.obs;
  final activityPermissionDenied = false.obs;
  final locationPermissionDenied = false.obs;

  final batteryLevel = 0.obs;
  final batteryState = BatteryState.unknown.obs;
  bool get isBatteryLow =>
      batteryLevel.value < 30 && batteryState.value != BatteryState.charging;

  String get batteryStateText {
    if (batteryState.value == BatteryState.charging) {
      return 'subject_home_battery_charging'.tr;
    }
    if (batteryState.value == BatteryState.full) {
      return 'subject_home_battery_full'.tr;
    }
    if (batteryLevel.value < 30) return 'subject_home_battery_low'.tr;
    return 'common_normal'.tr;
  }

  final isConnected = false.obs;
  String get connectivityText =>
      isConnected.value ? 'common_connected'.tr : 'common_disconnected'.tr;

  final isReporting = false.obs;
  final isSendingEmergency = false.obs;

  // ── 의존성 ─────────────────────────────────────────────────────────
  @protected
  final tokenDs = TokenLocalDatasource();
  final _battery = Battery();
  final _connectivity = Connectivity();

  /// arguments['deviceData'] 캐시 — Dashboard 진입 시 중복 API 호출 방지
  Map<String, dynamic>? get _deviceData {
    final args = Get.arguments;
    if (args is Map && args['deviceData'] is Map) {
      return Map<String, dynamic>.from(args['deviceData'] as Map);
    }
    return null;
  }

  // ── 라이프사이클 ─────────────────────────────────────────────────────

  @override
  void onInit() {
    super.onInit();
    HeartbeatService.warmUpStepSubscription();
    _checkNotificationPermission();
    refreshActivityPermissionStatus();
    refreshLocationPermissionStatus();
    _initBattery();
    _initConnectivity();
    _autoRequestSensorPermissionIOSIfNeeded();
    Get.find<StabilityService>().refresh();
    loadStatus().then((_) => onAfterLoad());
    // 잔존 subject_safety_net 알림 정리 (Android 전용, iOS no-op) — WorkManager
    // 백그라운드 실행에서 이 정리가 실패했을 가능성에 대비한 포그라운드 안전망.
    // `lastHeartbeatDate == today` 게이트 없이 무조건 시도한다: 예약시각 이전이면
    // 남은 알림은 반드시 어제 이전 것(오늘 미수신 체크는 아직 발생 안 함)이라 안전하고,
    // 예약시각 이후라면 이 진입 자체가 자동 재전송을 트리거하므로(2차 안전망) 역시 안전.
    LocalAlarmService.cancelSubjectSafetyNet();
  }

  @override
  void onResumed() {
    super.onResumed();
    _refreshActivityPermissionAndWarmUpIfGranted();
    refreshLocationPermissionStatus();
    Get.find<StabilityService>().refresh();
    loadScheduleFromLocal().then((_) => onResumedRoleSpecific());
    LocalAlarmService.cancelSubjectSafetyNet();
    // 코드를 공유하고 돌아온 사이 보호자가 연결·구독했을 수 있다 — 꺼진 버튼이 그대로 남지 않게 한다.
    if (_countLoaded.value && receivingGuardians == 0) unawaited(_recheckGuardianCounts());
  }

  /// 배터리 사용 제한 해제 경고 위젯 탭 시 호출 — 설명 다이얼로그 표시 후
  /// 사용자가 [설정 열기]를 선택하면 OS 앱 정보 페이지로 진입.
  /// 사용자가 "배터리 → 제한 없음" 경로를 모를 수 있으므로 사전 안내 필수.
  Future<void> openBatteryOptimizationSettings() async {
    await AppDialog.show<void>(
      GlassAlertDialog(
        icon: Icons.battery_charging_full_rounded,
        title: Text('stability_battery_dialog_title'.tr),
        content: Text('stability_battery_dialog_message'.tr),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('common_later'.tr),
          ),
          TextButton(
            onPressed: () async {
              Get.back();
              await Get.find<StabilityService>().openBatterySettings();
            },
            child: Text('permission_hibernation_go_to_settings'.tr),
          ),
        ],
      ),
    );
  }

  /// 포그라운드 복귀 시 활동 권한 상태 재확인 + denied → granted 전환 시 warmUp 재호출.
  /// 사용자가 OS 설정에서 권한을 늦게 허용하고 돌아온 경우, Google Fit 구독을
  /// 즉시 선점해 D0 갭을 추가로 좁힌다. fire-and-forget — UI 흐름 블로킹 없음.
  Future<void> _refreshActivityPermissionAndWarmUpIfGranted() async {
    final wasDenied = activityPermissionDenied.value;
    await refreshActivityPermissionStatus();
    if (wasDenied && !activityPermissionDenied.value) {
      HeartbeatService.warmUpStepSubscription();
    }
  }

  // ── 카드 상태 (공통 계산 getter) ─────────────────────────────────────

  bool get isScheduleInFuture {
    final now = DateTime.now();
    final scheduled = DateTime(now.year, now.month, now.day,
        heartbeatHour.value, heartbeatMinute.value);
    return scheduled.isAfter(now);
  }

  /// 'reported' | 'pending' | 'waiting'
  String get checkCardState {
    // 알림을 눌러 확인하려 했지만 서버가 아직 받지 못함 — 확인된 것처럼 보이지 않게 한다.
    if (selfCare.confirmFailed.value) return 'waiting';
    if (isReportedToday) return 'reported';
    if (isScheduleInFuture) return 'pending';
    return 'waiting';
  }

  /// 시계 바늘이 가리킬 시각 — 오늘 보고했으면 **실제 보고된 시각**(본문 문구와 같은 값),
  /// 아직이면 안부 예약 시각. 보고 시각 기록을 읽을 수 없으면 예약 시각으로 둔다.
  ({int hour, int minute}) get clockTime {
    if (checkCardState == 'reported') {
      final parts = lastHeartbeatTime.split(':');
      if (parts.length == 2) {
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour != null && minute != null) return (hour: hour, minute: minute);
      }
    }
    return (hour: heartbeatHour.value, minute: heartbeatMinute.value);
  }

  String get checkCardTitle {
    if (selfCare.confirmFailed.value) return 'self_care_unconfirmed_title'.tr;
    switch (checkCardState) {
      case 'reported':
        final date = lastHeartbeatDate;
        if (date.isNotEmpty) {
          return '${'subject_home_check_title_last'.tr}${labelSeparator(koSpaced: true)}$date';
        }
        return 'subject_home_check_title_last'.tr;
      case 'pending':
        return 'subject_home_check_title_scheduled'.tr;
      case 'waiting':
        return 'subject_home_check_title_checking'.tr;
      default:
        return 'subject_home_check_title_scheduled'.tr;
    }
  }

  String get checkCardBody {
    if (selfCare.confirmFailed.value) return 'self_care_unconfirmed_body'.tr;
    switch (checkCardState) {
      case 'reported':
        final raw =
            lastHeartbeatTime.isNotEmpty ? lastHeartbeatTime : heartbeatTime.value;
        final displayTime = formatHhmmToDisplay(raw);
        return 'subject_home_check_body_reported'
            .trParams({'time': displayTime});
      case 'pending':
        return 'subject_home_check_body_scheduled'
            .trParams({'time': heartbeatTime.value});
      case 'waiting':
        return 'subject_home_check_body_waiting'
            .trParams({'time': heartbeatTime.value});
      default:
        return 'subject_home_check_body_scheduled'
            .trParams({'time': heartbeatTime.value});
    }
  }

  // ── 권한 (공통) ─────────────────────────────────────────────────────

  Future<void> _checkNotificationPermission() async {
    notificationGranted.value =
        await Permission.notification.status.isGranted;
  }

  /// 걸음수 권한 상태 확인 — 진입/복귀 시 호출
  /// Android: ACTIVITY_RECOGNITION
  /// iOS: CMMotionActivityManager (Permission.sensors)
  Future<void> refreshActivityPermissionStatus() async {
    try {
      final status = Platform.isAndroid
          ? await Permission.activityRecognition.status
          : await Permission.sensors.status;
      activityPermissionDenied.value = !status.isGranted;
    } catch (_) {
      // 권한 체크 실패 시 경고를 띄우지 않는다 — 사용자 혼란 방지
    }
  }

  /// 경고 텍스트 탭 시 권한 재요청.
  /// 권한이 새로 허용되면 Google Fit 구독을 즉시 선점해 D0 갭 축소.
  Future<void> requestActivityPermissionAgain() async {
    try {
      if (Platform.isAndroid) {
        final status = await Permission.activityRecognition.status;
        if (status.isPermanentlyDenied) {
          await _showActivitySettingsDialog();
        } else {
          await Permission.activityRecognition.request();
        }
      } else if (Platform.isIOS) {
        final status = await Permission.sensors.status;
        if (status.isPermanentlyDenied || status.isRestricted) {
          await _showActivitySettingsDialog();
        } else if (status.isDenied) {
          await Permission.sensors.request();
        }
      }
    } finally {
      await refreshActivityPermissionStatus();
      // 권한이 허용된 직후 Google Fit 구독을 즉시 선점 — fire-and-forget.
      if (!activityPermissionDenied.value) {
        HeartbeatService.warmUpStepSubscription();
      }
    }
  }

  Future<void> refreshLocationPermissionStatus() async {
    try {
      final status = await Permission.locationWhenInUse.status;
      locationPermissionDenied.value = !status.isGranted;
    } catch (_) {
      // 권한 체크 실패 시 경고를 띄우지 않는다
    }
  }

  Future<void> requestLocationPermissionAgain() async {
    try {
      final status = await Permission.locationWhenInUse.status;
      if (status.isPermanentlyDenied || status.isRestricted) {
        await _showLocationSettingsDialog();
      } else {
        await Permission.locationWhenInUse.request();
      }
    } finally {
      await refreshLocationPermissionStatus();
    }
  }

  /// iOS 자동 권한 요청 — 재설치/최초 진입 케이스에서 notDetermined 상태라면
  /// 첫 진입 시 시스템 팝업을 자동으로 띄운다.
  Future<void> _autoRequestSensorPermissionIOSIfNeeded() async {
    if (!Platform.isIOS) return;
    try {
      final status = await Permission.sensors.status;
      if (status.isDenied) {
        await Permission.sensors.request();
        await refreshActivityPermissionStatus();
      }
    } catch (_) {}
  }

  Future<void> _showActivitySettingsDialog() async {
    final goToSettings = await AppDialog.show<bool>(
      GlassAlertDialog(
        icon: Icons.directions_walk_rounded,
        title: Text('gs_activity_permission_settings_title'.tr,
            style: AppTextTheme.headlineSmall(
                fw: FontWeight.w700, color: GlassColors.title)),
        content: Text('gs_activity_permission_settings_body'.tr,
            style: AppTextTheme.bodyMedium(color: GlassColors.body)),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('gs_activity_permission_settings_go'.tr),
          ),
        ],
      ),
    );
    if (goToSettings == true) {
      await openAppSettings();
    }
  }

  Future<void> _showLocationSettingsDialog() async {
    final goToSettings = await AppDialog.show<bool>(
      GlassAlertDialog(
        icon: Icons.location_on_rounded,
        title: Text('location_permission_settings_title'.tr,
            style: AppTextTheme.headlineSmall(
                fw: FontWeight.w700, color: GlassColors.title)),
        content: Text(
            Platform.isIOS
                ? 'location_permission_settings_body_ios'.tr
                : 'location_permission_settings_body_android'.tr,
            style: AppTextTheme.bodyMedium(color: GlassColors.body)),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('gs_activity_permission_settings_go'.tr),
          ),
        ],
      ),
    );
    if (goToSettings == true) {
      await openAppSettings();
    }
  }

  // ── 배터리 ─────────────────────────────────────────────────────────

  Future<void> _initBattery() async {
    try {
      batteryLevel.value = await _battery.batteryLevel;
      batteryState.value = await _battery.batteryState;
    } catch (_) {
      // 시뮬레이터/에뮬레이터 등 배터리 정보 미제공 환경 대응
    }

    _battery.onBatteryStateChanged.listen((state) async {
      batteryState.value = state;
      try {
        batteryLevel.value = await _battery.batteryLevel;
      } catch (_) {}
    });
  }

  // ── 네트워크 ───────────────────────────────────────────────────────

  Future<void> _initConnectivity() async {
    final result = await _connectivity.checkConnectivity();
    _updateConnectivity(result);
    _connectivity.onConnectivityChanged.listen(_updateConnectivity);
  }

  void _updateConnectivity(List<ConnectivityResult> results) {
    final wasConnected = isConnected.value;
    isConnected.value = results.any((r) => r != ConnectivityResult.none);

    if (!wasConnected && isConnected.value) {
      _sendPendingHeartbeat();
    }
  }

  Future<void> _sendPendingHeartbeat() async {
    final deviceToken = await tokenDs.getDeviceToken();
    if (deviceToken == null) return;
    await HeartbeatService().sendPending(deviceToken);
    try {
      await onHeartbeatSent();
    } catch (_) {
      // 상태 재로드 실패는 swallow — heartbeat 전송 자체는 성공
    }
  }

  // ── 상태 로드 ──────────────────────────────────────────────────────

  Future<void> loadStatus() async {
    await getReloadedPrefs();
    final cached = _deviceData;
    final cachedCode = cached?['invite_code'] as String?;
    if (cachedCode != null && cachedCode.isNotEmpty) {
      _inviteCode.value = cachedCode;
    } else {
      _inviteCode.value = await tokenDs.getInviteCode() ?? '';
    }
    await loadScheduleFromLocal();
    await _syncScheduleFromServer();
  }

  Future<void> pullToRefresh() async {
    await getReloadedPrefs();
    _inviteCode.value = await tokenDs.getInviteCode() ?? '';
    await loadScheduleFromLocal();
    await _syncScheduleFromServer(forceRemote: true);
  }

  /// 서버에서 heartbeat 스케줄 + 구독 상태 + 보호자 수 동기화
  /// G+S Dashboard 진입 시 deviceData arguments가 있으면 캐시 사용 (forceRemote=false 기본).
  ///
  /// **Android schedule 등록은 cached/원격 양쪽 분기에서 모두 수행한다** — Dashboard
  /// 쪽 register가 #2 (4단계 비원자성)으로 partial fail이 났더라도 SafetyHome 진입에서
  /// 한 번 더 보강. schedule()은 cancel+register idempotent라 중복 호출 비용은 무시할 수준.
  /// 서버 호출이 실패한 catch 분기에서도 로컬 저장값으로 fallback schedule을 시도해
  /// "WorkManager에 아무것도 등록되지 않은 채 사용자가 앱을 닫는" 영구 미전송 경로를 차단.
  Future<void> _syncScheduleFromServer({bool forceRemote = false}) async {
    final cached = forceRemote ? null : _deviceData;
    if (cached != null) {
      final hour = cached['heartbeat_hour'] as int? ?? 18;
      final minute = cached['heartbeat_minute'] as int? ?? 0;
      _applyGuardianCounts(cached);
      if (receivingGuardians == 0) unawaited(_recheckGuardianCounts());
      applySchedule(hour, minute);
      await applyShareStepsFromDevice(cached);
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(hour, minute);
      }
      return;
    }

    final deviceToken = await tokenDs.getDeviceToken();
    if (deviceToken == null) return;
    try {
      final data = await DeviceRemoteDatasource().getMyDevice(deviceToken);
      final hour = data['heartbeat_hour'] as int? ?? 18;
      final minute = data['heartbeat_minute'] as int? ?? 0;
      // 구독 상태는 배너 광고 등 다른 화면이 tokenDs로 읽으므로 저장은 유지.
      // 단일 소스 SubscriptionService.set으로 일원화(쓰기만). **안전코드 페이지는
      // 이 값을 읽기-게이트로 쓰지 않는다 — 게이팅은 guardianCount만으로 판정**(구독
      // 만료여도 연결된 보호자가 있으면 동작). 여기서 set은 보호자 모니터링 화면
      // (대시보드/알림)이 동일 isActive Rx를 즉시 반영하도록 하기 위한 데이터 흐름일 뿐.
      final subscriptionActive = data['subscription_active'] as bool? ?? false;
      if (Get.isRegistered<SubscriptionService>()) {
        await Get.find<SubscriptionService>().set(subscriptionActive);
      } else {
        await tokenDs.saveSubscriptionActive(subscriptionActive);
      }
      _applyGuardianCounts(data);

      await tokenDs.saveHeartbeatSchedule(hour, minute);
      applySchedule(hour, minute);
      // 걸음수 공개 여부(시각 설정 창의 스위치) — 표시용 캐시. 예약과 무관하다.
      await applyShareStepsFromDevice(data);
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(hour, minute);
      }
      // iOS LocalAlarm은 최초 설치·재설치·예약시각 변경 시에만 등록(matchDateTimeComponents.time).
      // _onHeartbeatSent는 iOS 알람을 건드리지 않는다. G+S는 _scheduleHeartbeatIfGS가 담당.
    } catch (_) {
      // 서버 동기화 실패 — 로컬 저장값으로 fallback schedule 등록.
      // 첫 설치 직후 sync 실패 + 첫 heartbeat 실패가 결합돼도 WorkManager는 깔린 상태로 종료.
      if (Platform.isAndroid) {
        try {
          final (h, m) = await tokenDs.getHeartbeatSchedule();
          await HeartbeatWorkerService.schedule(h, m);
        } catch (_) {}
      }
    }
  }

  // ── 액션 (공통) ─────────────────────────────────────────────────────

  void copyInviteCode() {
    // "복사됨" 스낵바가 떠 있는 동안 다시 누르면 무시한다 — 두 번 눌러 스낵바가 겹쳐 쌓이지 않게(2026-12-12).
    if (Get.isSnackbarOpen) return;
    Clipboard.setData(ClipboardData(text: _inviteCode.value));
    AppSnackbar.message('subject_home_code_copied'.tr);
  }

  void shareInviteCode() {
    SharePlus.instance.share(
      ShareParams(
        text: 'subject_home_share_text'.trParams({'code': _inviteCode.value}),
        subject: 'subject_home_share_subject'.tr,
      ),
    );
  }

  /// 안전 보고 버튼: heartbeat 즉시 전송 — Template Method
  /// 하루 1회 제한 — 동일 날짜 재시도 시 안내 메시지 표시 후 차단
  Future<void> reportNow() async {
    if (isReporting.value) return;

    final today = formatYmd(DateTime.now());
    final lastManualDate = await tokenDs.getLastManualReportDate();
    if (lastManualDate == today) {
      AppSnackbar.message('subject_home_manual_report_limit_reached'.tr);
      return;
    }

    isReporting.value = true;
    try {
      final delivered = await HeartbeatService()
          .execute(manual: true, isInteractiveAtTrigger: true);

      // ⚠️ 서버 도달 실패 시 성공을 주장하지 않는다.
      //
      // `execute()`는 ① 다른 전송이 진행 중이면(`_busy`) 조용히 스킵하고,
      // ② 3회 재시도가 모두 실패하면 보류 큐에 저장만 하고 돌아온다. 과거에는 반환값이
      // 없어 두 경우 모두 "보호자에게 안부를 전했습니다"를 띄우고 **하루 1회 수동 보고
      // 제한까지 소모**했다 — 아무것도 보내지 않은 채로. 특히 ①은 포그라운드 일괄
      // 재전송이 들어오면 창이 수십 초로 넓어져 재현이 쉬워진다.
      //
      // 실패 시 `lastManualReportDate`를 저장하지 않으므로 사용자는 곧바로 다시 시도할 수
      // 있다. 보류 큐에는 이미 담겨 있어 통신 복구 시 자동 전송된다.
      if (!delivered) {
        AppSnackbar.message('onboarding_registration_failed_message'.tr);
        return;
      }

      await tokenDs.saveLastManualReportDate(today);
      // hook은 try/catch로 감싸 swallow — heartbeat 자체는 성공했으므로
      // reload 실패가 사용자에게 misleading "전송 실패" 안내를 만들지 않도록 한다.
      try {
        await onHeartbeatSent();
      } catch (_) {}
      if (selfCare.isInUse) unawaited(selfCare.load());
      // 받을 사람이 없으면 전했다고 하지 않는다(서버 응답 `no_receiver`, [NoReceiverStore]).
      AppSnackbar.message(
        await NoReceiverStore.get()
            ? 'nse_no_receiver_title'.tr
            : actions.selfOnly
                ? 'self_care_confirm_default'.tr
                : 'subject_home_manual_report_sent'.tr,
      );
    } finally {
      isReporting.value = false;
    }
  }

  /// 긴급 도움 요청: urgent alert 즉시 생성 + 보호자 전원에게 긴급 Push 발송.
  /// 위치는 사용자 동의 기반으로 1회 수집하여 첨부하되, 권한 거부/GPS 실패/타임아웃
  /// 어떤 경우에도 긴급 API 호출 자체는 반드시 실행된다.
  ///
  /// [toContact]는 나를 위한 안부의 연락받을 분께도 보낼지(둘 다 쓰는 사람이 직접 고른 경우만 true).
  Future<void> sendEmergency({
    String? message,
    bool toGuardians = true,
    bool toContact = false,
  }) async {
    if (isSendingEmergency.value) return;
    isSendingEmergency.value = true;
    try {
      final deviceToken = await tokenDs.getDeviceToken();
      final deviceId = await tokenDs.getDeviceId();
      if (deviceToken == null || deviceId == null) return;

      final location = await captureEmergencyLocation();
      '[긴급] API 전송 직전 좌표: ${location == null ? "null" : "${location.latitude}, ${location.longitude} (acc=${location.accuracyMeters})"}'
          .printLog();

      final sent = await EmergencyRemoteDatasource(deviceToken).send(
        deviceId,
        location: location,
        message: message,
        toGuardians: toGuardians,
        toContact: toContact,
      );

      // 아무에게도 가지 않았으면 보냈다고 말하지 않는다. 서버가 수를 알려 주지 않으면(null) 성공으로 본다.
      final guardiansOk = toGuardians && sent.guardians != 0;
      final contactOk = toContact && sent.contact != false;
      if (!guardiansOk && !contactOk) {
        AppSnackbar.message('subject_home_emergency_failed'.tr, type: SnackType.error);
        return;
      }
      AppSnackbar.message(
        [
          if (guardiansOk)
            location != null ? 'emergency_sent_with_location'.tr : 'emergency_sent_without_location'.tr
          else if (toGuardians)
            'subject_home_emergency_failed'.tr,
          if (contactOk) 'self_care_send_done'.tr else if (toContact) 'self_care_send_failed'.tr,
        ].join('\n'),
      );
    } catch (_) {
      AppSnackbar.message('subject_home_emergency_failed'.tr);
    } finally {
      isSendingEmergency.value = false;
    }
  }
}
