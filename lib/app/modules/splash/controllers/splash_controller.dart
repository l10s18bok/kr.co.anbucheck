import 'dart:async';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/modules/guardian_notifications/controllers/guardian_notifications_controller.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tzlib;
import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/utils/notification_text_cache.dart';
import 'package:anbucheck/app/core/network/api_client_factory.dart';
import 'package:anbucheck/app/core/services/ad_service.dart';
import 'package:anbucheck/app/core/services/fcm_service.dart';
import 'package:anbucheck/app/core/services/iap_service.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/self_care_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/self_care_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/version_remote_datasource.dart';
import 'package:anbucheck/app/data/repositories/self_care_repository_impl.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/routes/app_pages.dart';
import 'package:anbucheck/firebase_options.dart';
import 'package:anbucheck/app/core/utils/device_timezone.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/update_dialog.dart';
import 'package:anbucheck/app/core/services/first_run_entry.dart';

/// Splash 컨트롤러
/// 흐름: 네이티브 스플래시 제거 → 서비스 초기화 → 버전 체크 → 홈 or 모드 선택
class SplashController extends BaseController {
  final _tokenDs = TokenLocalDatasource();
  final _versionDs = VersionRemoteDatasource();

  /// PackageInfo 조회 실패 시에만 쓰는 fallback (pubspec version과 맞춰둠).
  /// 정상 경로는 _currentAppVersion()가 실제 설치된 빌드 버전을 읽는다 —
  /// 하드코딩 버전을 서버에 보내면 출시 후 DB latest_version을 올렸을 때
  /// 최신 빌드 사용자에게도 잘못된 업데이트 안내가 뜨는 footgun이 생기므로.
  static const String _appVersionFallback = '2.0.0';

  @override
  void onInit() {
    super.onInit();
    _initialize();
  }

  Future<void> _initialize() async {
    // 네이티브 스플래시 제거 → Flutter Splash 화면 표시
    FlutterNativeSplash.remove();

    // 서비스 초기화 + 최소 스플래시 시간 보장 (애니메이션 1회 완료)
    // Android 광고 초기화도 여기서 나란히 한다 — main()에서 하면 첫 화면이 1~1.5초 늦게 뜬다(2026-12-12).
    await Future.wait([
      _initServices(),
      Future.delayed(const Duration(milliseconds: 2000)),
      if (!Platform.isIOS && !Get.isRegistered<AdService>())
        Get.putAsync(() => AdService().init(), permanent: true),
    ]);

    // 업데이트 전 온보딩이 예약한 무료체험 종료 로컬 알림을 지운다 — 이제 서버가 종료 당일 알림을 보낸다
    // (2026-12-18). 예약분만 ID로 지우는 것이라 다른 예약(iOS 오프라인 폴백 등)은 건드리지 않는다.
    unawaited(LocalAlarmService.cancelTrialEnded().catchError((_) {}));

    // 1. 버전 체크 (실패해도 계속 진행) — 런치 경로에 따라 분기:
    //    · heartbeat 전송 유도 알림(subject_safety_net/gs_deadman/safety_net/
    //      send_failed) 런치 → 버전 체크 자체를 skip(강제 포함). 앱의 핵심기능인
    //      안부 전송이 우선이며, 서버가 heartbeat를 영구 하위호환으로 받으므로
    //      구버전 전송도 항상 도달한다(PRD-BackEnd §4.6 계약).
    //    · 그 외 알림(보호자 alert_* 등) 런치 → 강제 업데이트는 적용하되 일반(선택적)
    //      업데이트는 suppress(알림 의도 방해 방지).
    //    · 일반 아이콘 실행 → 강제·일반 모두 적용.
    //    pending 플래그는 여기서 읽기만 하고 소비하지 않는다(아래 라우팅에서 소비).
    if (!_isHeartbeatNotificationLaunch()) {
      final forceUpdate =
          await _checkVersion(allowOptional: !_isAnyNotificationLaunch());
      if (forceUpdate) return;
    }

    // 2. 기등록 여부 확인 → 해당 홈으로 이동
    final deviceToken = await _tokenDs.getDeviceToken();
    final userRole = await _tokenDs.getUserRole();

    if (deviceToken != null && userRole != null) {
      // iOS 복귀 사용자: 권한 화면을 거치지 않으므로 여기서 AdMob 초기화.
      // ATT 상태는 이전 설치에서 이미 결정되어 있어 재요청 불필요.
      if (Platform.isIOS && !Get.isRegistered<AdService>()) {
        await Get.putAsync(() => AdService().init(), permanent: true);
      }

      if (userRole == 'subject') {
        Get.offNamed(AppRoutes.safetyHome,
            arguments: {'role': HomeRole.subject});
      } else {
        Get.offNamed(AppRoutes.guardianDashboard);
        // 로컬 안전망 알림(iOS `gs_deadman` / Android `safety_net`·`send_failed`) 탭으로
        // kill 상태 런치된 경우: dashboard를 base로 두고 safety_home을 그 위에 push
        // (뒤로가기 시 dashboard 복귀). 미전송 heartbeat 재전송 + 안내 다이얼로그는
        // Dashboard 컨트롤러 onResumed가 처리. 포그라운드/백그라운드 경로
        // (_routeToSafetyHome)와 동일하게 safety_home으로 통일한다.
        final pendingTap = FcmService.pendingLaunchNotificationType;
        if (pendingTap == LocalAlarmService.alarmPayload ||
            pendingTap == LocalAlarmService.safetyNetPayload ||
            pendingTap == LocalAlarmService.sendFailedPayload) {
          FcmService.pendingLaunchNotificationType = null;
          Get.toNamed(AppRoutes.safetyHome,
              arguments: {'role': HomeRole.guardianSubject});
        }
        // kill 상태에서 FCM 푸시 알림 탭으로 런치된 경우:
        // dashboard를 base로 두고 알림 목록을 그 위에 push (뒤로가기 시 dashboard 복귀).
        // emergency 포함 모든 FCM 푸시는 알림 목록으로 이동 — 지도 직행 없음
        // (지도는 알림 목록의 [위치 보기] 버튼이 유일 진입점). 포그라운드/백그라운드
        // 경로(_handleNotificationTap)와 동일하게 통일한다.
        final pendingFcm = FcmService.pendingLaunchFcmType;
        if (pendingFcm != null) {
          FcmService.pendingLaunchFcmType = null;

          // 구독 만료/Grace Period(`subscription_*`)는 여기서 라우팅하지 않는다 —
          // kill 런치 시 기본 진입점인 대시보드에 머물러 구독 만료 배너([구독하기])가
          // 그대로 노출된다(기존 동작 유지). 그 외 푸시는 알림 목록으로 — 단 어제 보낸 알림이고
          // 오늘 목록이 비어 있을 것이면 대시보드에 머문다(아래).
          const guardianAlertTypes = {
            'alert', 'alert_urgent', 'alert_warning', 'alert_caution',
            'alert_emergency', 'alert_resolved', 'alert_cleared',
            'auto_report', 'manual_report', 'alert_info', 'location_share',
          };
          final pendingSentAt = FcmService.pendingLaunchFcmSentAt;
          FcmService.pendingLaunchFcmSentAt = null;
          if (guardianAlertTypes.contains(pendingFcm)) {
            // 펼친 폴더블이면 대시보드를 유지한 채 오른쪽 pane에, 아니면 기존처럼 push.
            // 어제 보낸 알림이고 오늘 목록이 비어 있을 것이면 대시보드에 머문다 —
            // 판단은 알림 목록 조회(최대 5초, 실패면 대시보드)로 하고, 그동안 대시보드가 먼저 보인다.
            FcmService.shouldOpenNotificationList(pendingSentAt).then((open) {
              // 기다리는 사이 사용자가 대시보드를 떠났으면 그 화면을 덮지 않는다.
              if (open && Get.currentRoute == AppRoutes.guardianDashboard) {
                AppNav.pushFromLaunch(AppRoutes.guardianNotifications);
              } else {
                GuardianNotificationsController.dropHandOff();
              }
            });
          } else if (pendingFcm == 'subject_safety_net' ||
              pendingFcm == 'heartbeat_push' ||
              pendingFcm == 'self_care_check') {
            // `heartbeat_push`: iOS 전달 완료 알림 본문 탭(또는 확장이 못 돈 원본)으로 kill 런치된 경우 —
            // 앱이 떠 있을 때(_routeToSafetyHome)와 같게 안부 홈으로 간다(2026-12-11 사용자 결정).
            // 위치 버튼 탭은 여기 오지 않는다(`pendingLaunchShare`) — 대시보드에 머문 채 위치만 보낸다.
            // G+S 대상자 본인 안부유도 푸시(서버, Android)로 kill 런치된 경우 —
            // gs_deadman/safety_net 로컬 알림과 동일하게 dashboard를 base로 두고
            // safety_home을 push. 미전송 heartbeat 재전송 + 안내 다이얼로그는
            // Dashboard 컨트롤러 onResumed가 처리(플래그 set).
            FcmService.pendingSafetyNetDialog = true;
            Get.toNamed(AppRoutes.safetyHome,
                arguments: {'role': HomeRole.guardianSubject});
          } else if (pendingFcm == 'self_care_notice') {
            AppNav.pushFromLaunch(AppRoutes.selfCareEdit);
          }
        }
      }

    } else {
      // 모드 선택 화면 없음(2026-12-18) — 두 플랫폼 모두 보호자로 시작한다. 옛 대상자 재설치·G+S 재설치 확인은
      // [FirstRunEntry]가 한다.
      await FirstRunEntry.start(replaceAll: false);
    }
  }

  /// 기존 main()에서 수행하던 무거운 초기화를 Splash 화면에서 처리
  Future<void> _initServices() async {
    // timezone 초기화
    tz.initializeTimeZones();
    try {
      // flutter_timezone 5: TimezoneInfo → IANA 식별자 문자열만 꺼낸다(의미 동일)
      final localTzName = (await FlutterTimezone.getLocalTimezone()).identifier;
      // 서버 전송용 원본값 — getLocation 실패(→ 서울 폴백)와 무관하게 OS 값만 담는다.
      DeviceTimezone.current = localTzName;
      tzlib.setLocalLocation(tzlib.getLocation(localTzName));
    } catch (_) {
      tzlib.setLocalLocation(tzlib.getLocation('Asia/Seoul'));
    }

    // Firebase 초기화
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // HTTP 클라이언트 초기화
    ApiClientFactory.init(type: HttpClientType.getConnect);

    // FCM 백그라운드 핸들러 등록
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // WorkManager 초기화 — main()으로 이동 (앱 종료 후에도 콜백 등록 보장)

    // FCM 서비스 초기화
    await Get.putAsync(() => FcmService().init());

    // 인앱 결제 — purchaseStream은 앱 재시작 시 pending 트랜잭션을 재발행하므로
    // 보호자/대상자 모드 분기 이전에 등록해야 사용자가 UI로 진입하기 전에도
    // 콜백이 누락되지 않는다. (대상자 모드면 큐가 비어있어 비용 0)
    await Get.putAsync(() => IapService().init(), permanent: true);

    // 구독 활성 상태 단일 소스 — 보호자 모니터링(대시보드·알림) 게이트.
    // 영속값으로 init하여 만료 사용자가 콜드 스타트 시 곧바로 잠금 상태가 되게 한다.
    await Get.putAsync(() => SubscriptionService().init(), permanent: true);

    // 나를 위한 안부 — 홈·연결·안전 코드 화면이 함께 쓰는 상태. 여기서는 휴대폰에 남은 마지막 값만 읽고,
    // 서버 조회는 대시보드가 연다(스플래시를 네트워크로 늦추지 않는다).
    final selfCareLocal = SelfCareLocalDatasource();
    final selfCareRepo = Get.put<SelfCareRepository>(
      SelfCareRepositoryImpl(SelfCareRemoteDatasource(_tokenDs), selfCareLocal),
      permanent: true,
    );
    await Get.putAsync(() => SelfCareService(selfCareRepo, selfCareLocal).init(), permanent: true);

    // iOS 로컬 알림 텍스트 캐시 (백그라운드 isolate에서 .tr 사용 불가 → 캐시)
    await NotificationTextCache.cacheAll();

  }

  /// heartbeat 전송 유도 알림(Android subject_safety_net / iOS gs_deadman /
  /// 잔존 safety_net / Android send_failed)으로 런치됐는지 — 버전 체크를 통째로
  /// skip할지 판정. (플래그는 읽기만 — 소비는 _initialize 라우팅에서)
  bool _isHeartbeatNotificationLaunch() {
    final tap = FcmService.pendingLaunchNotificationType;
    if (tap == LocalAlarmService.alarmPayload ||
        tap == LocalAlarmService.safetyNetPayload ||
        tap == LocalAlarmService.sendFailedPayload) {
      return true;
    }
    // 영수증 [📍 위치 전달하기] 버튼 런치 — 화면은 옮기지 않지만 위치를 보내야 하니 버전 체크로 막지 않는다.
    if (FcmService.pendingLaunchShare) return true;
    final fcm = FcmService.pendingLaunchFcmType;
    return fcm == 'subject_safety_net' || fcm == 'heartbeat_push' || fcm == 'self_care_check';
  }

  /// 알림 탭으로 런치됐는지(종류 무관) — 일반 업데이트 suppress 판정용.
  bool _isAnyNotificationLaunch() =>
      FcmService.pendingLaunchNotificationType != null ||
      FcmService.pendingLaunchFcmType != null ||
      FcmService.pendingLaunchShare;

  /// 버전 체크 — 강제 업데이트 필요 시 true 반환(이 경우 앱 진행 차단).
  /// [allowOptional]=false면 일반(선택적) 업데이트 안내는 띄우지 않는다.
  Future<bool> _checkVersion({required bool allowOptional}) async {
    final platform = Platform.isIOS ? 'ios' : 'android';
    final currentVersion = await _currentAppVersion();
    final data = await _versionDs.checkVersion(platform, currentVersion);
    if (data == null) return false;

    final forceUpdate = data['force_update'] as bool? ?? false;
    final latestVersion = data['latest_version'] as String? ?? currentVersion;
    final storeUrl = data['store_url'] as String? ?? '';

    if (forceUpdate) {
      await _showForceUpdateDialog(latestVersion, storeUrl);
      return true;
    }

    // 일반(선택적) 업데이트 — 알림 런치가 아니고(allowOptional), store_url이 있으며,
    // 서버 latest_version이 현재 버전보다 높을 때만 안내(건너뛰기 가능).
    if (allowOptional &&
        storeUrl.isNotEmpty &&
        _compareVersions(currentVersion, latestVersion) < 0) {
      await _showOptionalUpdateDialog(latestVersion, storeUrl);
    }
    return false;
  }

  /// 실제 설치된 빌드 버전(pubspec `version`의 x.y.z, 빌드넘버 +N 제외).
  /// 조회 실패 시에만 fallback 상수 사용.
  Future<String> _currentAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version;
    } catch (_) {
      return _appVersionFallback;
    }
  }

  /// 버전 문자열 비교(서버 _compare_versions와 동일 규칙):
  /// a<b → -1, a==b → 0, a>b → 1. 잘못된 파트는 0으로 처리.
  int _compareVersions(String a, String b) {
    final pa = a.split('.');
    final pb = b.split('.');
    final len = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < len; i++) {
      final na = i < pa.length ? (int.tryParse(pa[i]) ?? 0) : 0;
      final nb = i < pb.length ? (int.tryParse(pb[i]) ?? 0) : 0;
      if (na != nb) return na < nb ? -1 : 1;
    }
    return 0;
  }

  /// 스토어로 이동(외부 앱/브라우저). 실패해도 조용히 무시.
  Future<void> _launchStore(String storeUrl) async {
    if (storeUrl.isEmpty) return;
    final uri = Uri.tryParse(storeUrl);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// 강제 업데이트 — [업데이트]만 노출, 닫기·뒤로가기 모두 차단.
  Future<void> _showForceUpdateDialog(String version, String storeUrl) async {
    await AppDialog.show(
      PopScope(
        canPop: false,
        child: UpdateDialog(
          title: 'update_required_title'.tr,
          message: 'update_required_message'.trParams({'version': version}),
          updateLabel: 'update_button'.tr,
          onUpdate: () => _launchStore(storeUrl),
        ),
      ),
      barrierDismissible: false,
      backdrop: GlassBackdropStyle.plain, // 어두운 스플래시 위 — 빛 덩어리·물결 없이 흐림만
    );
  }

  /// 일반(선택적) 업데이트 — [나중에] + [업데이트], 닫기 가능.
  Future<void> _showOptionalUpdateDialog(String version, String storeUrl) async {
    await AppDialog.show(
      UpdateDialog(
        title: 'update_available_title'.tr,
        message: 'update_available_message'.trParams({'version': version}),
        updateLabel: 'update_button'.tr,
        onUpdate: () {
          Get.back();
          _launchStore(storeUrl);
        },
        laterLabel: 'update_later_button'.tr,
        onLater: () => Get.back(),
      ),
      barrierDismissible: true,
      backdrop: GlassBackdropStyle.plain, // 어두운 스플래시 위 — 빛 덩어리·물결 없이 흐림만
    );
  }

}
