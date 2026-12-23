import 'dart:async';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/utils/no_receiver_store.dart';
import 'package:anbucheck/app/core/mixins/heartbeat_schedule_mixin.dart';
import 'package:anbucheck/app/core/services/app_open_service.dart';
import 'package:anbucheck/app/core/services/fcm_service.dart';
import 'package:anbucheck/app/core/services/guardian_subject_service.dart';
import 'package:anbucheck/app/core/services/heartbeat_service.dart';
import 'package:anbucheck/app/core/services/heartbeat_worker_service.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/core/services/location_share_service.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/data/datasources/local/heartbeat_lock_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/subject_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/user_remote_datasource.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/routes/app_pages.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/utils/label_separator.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';

/// 보호자 대시보드 컨트롤러
/// PRD 7.6: 대상자 목록, 상태 모니터링, 알림 레벨 표시
/// G+S(보호자 겸 대상자) 라이프사이클(활성화/해제/예약)만 이곳에서 담당하고,
/// heartbeat 자동 재전송 체크는 [GuardianSafetyCodeController]가 단독 소유한다.
class GuardianDashboardController extends BaseController
    with HeartbeatScheduleMixin {
  final subjects = <SubjectStatus>[].obs;

  /// 현재 카드 슬라이드 인덱스
  ///
  /// ⚠️ 이 컨트롤러는 permanent라 탭을 옮겨도 살아 있지만, 대시보드 화면(PageView)은 탭을 옮길
  /// 때마다 새로 만들어진다. 그래서 화면이 새로 만들어질 때 PageView는 이 값에서 시작해야 한다
  /// (page의 `initialPage`). 0부터 시작하면 화면엔 첫 카드가 보이는데 이 값은 예전 카드를 가리켜,
  /// 첫 카드의 활동량 애니메이션·막대 진입 연출이 멈춘 채로 보인다(2026-12-03 수정).
  final currentCardIndex = 0.obs;

  /// [currentCardIndex]와 같은 값의 **비반응형** 사본 — PageView `initialPage`용.
  /// Obx 안에서 `.value`를 읽으면 카드를 넘길 때마다 카드 목록 전체가 다시 빌드되므로 따로 둔다.
  int cardStartIndex = 0;

  void onCardPageChanged(int i) {
    cardStartIndex = i;
    currentCardIndex.value = i;
  }

  /// 30일 걸음수 캐시 (invite_code → 30일 배열). 차트 다이얼로그에서 사용.
  final monthlyStepsCache = <String, List<int?>>{}.obs;

  /// [내 걸음수] 30일 캐시 키. 자기 자신은 대상자 목록에 없고(self-link 차단)
  /// invite_code가 비어 있을 수도 있어, 대상자 코드와 절대 겹치지 않는 상수 키를 쓴다.
  static const String myStepsCacheKey = '__me__';

  /// 차트 다이얼로그 중복 오픈 방지 가드. 캘린더 아이콘 탭 → 30일 데이터 로드(서버
  /// 호출, 지연 가능) → 다이얼로그 표시 구간 동안 true. 로드 대기 중 다시 탭해 다이얼로그가
  /// 2개 뜨던 문제 차단. UI 바인딩이 아니라 단순 가드라 Rx 불필요.
  bool isChartDialogBusy = false;

  final _subjectDs = SubjectRemoteDatasource();

  /// 전화 후 앱 복귀 시 강조할 대상자 코드
  final highlightedInviteCode = RxnString();

  /// 구독 활성 여부 — 단일 소스 [SubscriptionService]에 위임(중복 Rx 제거).
  /// 만료 시 대상자 카드·걸음수 그래프 로드를 차단하는 게이트로 사용.
  /// 광고 자리에 fallback(추가 박스)이 보이는 중인가 — 넓은 화면에서 제목 줄의 작은 추가 버튼을
  /// 숨기는 데 쓴다(광고 위젯이 알려 줌).
  final adFallbackShown = false.obs;

  RxBool get isSubscriptionActive => _sub.isActive;

  // ── G+S (보호자 겸 대상자) 상태 ──
  final isAlsoSubject = false.obs;
  final inviteCode = ''.obs;
  final guardianCount = 0.obs;

  /// 지금 알림을 받을 수 있는(무료 체험·구독 중인) 보호자 수. null = 서버가 알려 주지 않음(모름).
  final reachableGuardianCount = RxnInt();

  /// 본인 구독은 끝났지만 **결제한 보호자 덕에 내 안부가 계속 전해지고**, 내가 지켜보는 사람도 없으며, 나를 위한 안부도
  /// 쓰지 않는다 — 만료 카드를 감춘다(2026-12-18). 이 사람에게는 구독이 끝나 달라지는 것이 없다.
  /// 나를 위한 안부를 쓰면 내 구독이 끝날 때 멈추므로 카드를 보인다. 서버의 만료 당일 알림을 건너뛰는 조건
  /// (`services/no_receiver.py` `notify_subscription_ended`)과 같은 기준이다.
  bool get coveredByPayingGuardian =>
      isAlsoSubject.value &&
      (reachableGuardianCount.value ?? 0) > 0 &&
      subjects.isEmpty &&
      !_selfCare.isRegistered;
  final isEnabling = false.obs;

  // ── G+S heartbeat 보고 상태 (SafetyCode 카드가 Obx로 구독) ──
  final _lastHeartbeatDate = ''.obs;
  final _lastHeartbeatTime = ''.obs;
  String get lastHeartbeatDate => _lastHeartbeatDate.value;
  String get lastHeartbeatTime => _lastHeartbeatTime.value;

  bool get isReportedToday {
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    return _lastHeartbeatDate.value == today;
  }

  bool get isScheduleInFuture {
    final now = DateTime.now();
    final scheduled = DateTime(
        now.year, now.month, now.day, heartbeatHour.value, heartbeatMinute.value);
    return scheduled.isAfter(now);
  }

  final _svc = Get.find<GuardianSubjectService>();
  final _sub = Get.find<SubscriptionService>();
  final _selfCare = Get.find<SelfCareService>();
  final _tokenDs = TokenLocalDatasource();
  final _userDs = UserRemoteDatasource();

  @override
  void onInit() {
    super.onInit();
    // 서비스에 이미 캐시된 데이터가 있으면 즉시 반영 (타이밍 문제 방지)
    if (_svc.subjects.isNotEmpty) _mapSubjects();
    // subjects 데이터 변경 시 자동 반영 (FCM 수신 후 서비스 갱신 포함)
    ever(_svc.subjects, (_) => _mapSubjects());
    // 구독 활성 전환 시 카드 마스킹 즉시 반영 — 실제값 ↔ (정상/걸음수 0) 재매핑.
    // /subjects는 정상 호출(연결관리와 공유)해 실제값이 캐시에 있으므로, 재구독 시
    // 재매핑만으로 즉시 해제(네트워크 불필요). 30일 차트 캐시는 잠금/해제 경계에서
    // 비워 다음 오픈 시 올바른 값(0 또는 실제)을 받게 한다. **표시 전용 — heartbeat 무관**.
    // 내 카드(나를 위한 안부)는 서비스 목록에 없고 여기서만 합친다.
    ever(_selfCare.entity, (_) => _mapSubjects());
    ever(inviteCode, (_) {
      if (_selfCare.isRegistered) _mapSubjects();
    });
    if (_selfCare.isRegistered) _mapSubjects();
    ever(_sub.isActive, (active) {
      monthlyStepsCache.clear();
      unawaited(_selfCare.load()); // 만료되면 서버가 나를 위한 안부도 멈추고, 구독하면 다시 시작한다
      if (active) {
        _loadSubjects(force: true); // 최신 실제값 확보 + 재매핑
      } else {
        _mapSubjects(); // 마스킹 적용 (재조회 불필요)
      }
    });
    _loadSubjectsAndSubscription();
    _loadSubjectState();
    _initGuardianSubjectMode();
    unawaited(_selfCare.confirmIfNeeded());
    // 앱이 새로 켜졌다 — 인증번호를 받으러 간 사이 정리됐으면 번호 칸으로 데려간다
    unawaited(_selfCare.resumeEmailCodeIfPending());
  }

  /// 탈퇴 후 같은 실행에서 재가입해 대시보드에 다시 들어올 때 — permanent라 [onInit]이 다시 돌지
  /// 않으므로 초기 로드를 직접 수행한다([resetSubjectState]가 만료로 리셋해 둔 구독 상태 갱신).
  void reloadAfterRegister() {
    _loadSubjectsAndSubscription(force: true);
    _loadSubjectState();
    _initGuardianSubjectMode();
    unawaited(_selfCare.confirmIfNeeded());
  }

  /// 앱이 포그라운드로 복귀 — 대상자 목록 갱신 + G+S heartbeat 재확인
  @override
  void onResumed() {
    super.onResumed();
    _loadSubjectsAndSubscription(force: true);
    _resumeGuardianSubjectMode();
    unawaited(_selfCare.confirmIfNeeded());
  }

  /// onInit 진입 시: G+S 스케줄 동기화 후 heartbeat 미전송 체크
  /// 순서가 중요 — isScheduleInFuture가 heartbeatHour/Minute를 참조하므로
  /// 스케줄 로드가 반드시 선행되어야 한다.
  ///
  /// **Rx race 차단**: `isAlsoSubject` 상태 검사는 Rx 값 대신 SharedPreferences를 직접
  /// 읽는다. onInit에서 `_loadSubjectState`(Rx 설정)와 이 함수가 병렬 실행되며,
  /// `_scheduleHeartbeatIfGS`가 catch 분기로 빠르게 종료되는 케이스에 `_loadSubjectState`
  /// 보다 먼저 끝나면 Rx 값이 아직 초기값(false)이라 첫 heartbeat 전송이 누락되는 race가
  /// 발생할 수 있었음. SharedPreferences는 onboarding의 saveIsAlsoSubject가 이미 완료한
  /// 시점이라 진실의 원천으로 안전.
  Future<void> _initGuardianSubjectMode() async {
    await _scheduleHeartbeatIfGS();
    final isAls = await _tokenDs.getIsAlsoSubject();
    if (!isAls) return;
    await _sendAndConsumeSafetyNetDialog();
  }

  /// onResumed 진입 시: G+S인 경우 로컬 스케줄 재로드 후 heartbeat 미전송 체크
  Future<void> _resumeGuardianSubjectMode() async {
    final isAls = await _tokenDs.getIsAlsoSubject();
    if (!isAls) return;
    await loadScheduleFromLocal();
    await _sendAndConsumeSafetyNetDialog();
  }

  /// FCM이 gs_deadman 로컬 알림 탭 시 호출 (이미 스택에 있을 때)
  Future<void> refreshAndSend() async {
    unawaited(_selfCare.confirmIfNeeded());
    final isAls = await _tokenDs.getIsAlsoSubject();
    if (!isAls) return;
    await loadScheduleFromLocal();
    await _sendAndConsumeSafetyNetDialog();
  }

  /// 안전망 알림 탭 진입 공통 처리 — 미전송이면 자동 전송한 뒤 상태 카드 강조를 요청한다(다이얼로그 없음).
  /// 탭 이전 전송 여부(alreadyReported/reportedTime)는 탭 시점에 FcmService가
  /// [FcmService.pendingAlreadyReported]/[FcmService.pendingReportedTime]에 미리 캡처해두므로
  /// (예전 다이얼로그 문구 분기용 — 지금은 카드 강조라 쓰지 않지만 캡처는 무해해 유지)
  Future<void> _sendAndConsumeSafetyNetDialog() async {
    await _reloadHeartbeatState();
    await _checkAndSendHeartbeat();
    // 안부를 보냈든 이미 보낸 날이든, 남아 있는 보호자 경고는 앱을 연 것만으로 풀린다(서버가 판단).
    unawaited(AppOpenService.report());
    // 잔존 subject_safety_net 알림 정리 (Android 전용, iOS no-op) — WorkManager
    // 백그라운드 실행에서 이 정리가 실패했을 가능성에 대비한 포그라운드 안전망.
    // `_checkAndSendHeartbeat` 성공 여부와 무관하게 독립적으로 시도한다: 예약시각
    // 이전이면 남은 알림은 반드시 어제 이전 것이라 안전하고, 예약시각 이후라면
    // 방금 `_checkAndSendHeartbeat`가 자동 재전송을 트리거했으므로 역시 안전.
    LocalAlarmService.cancelSubjectSafetyNet();
    FcmService.consumeSafetyNetHighlightIfPending(
        ok: isReportedToday || isScheduleInFuture);
    // 안부 알림 탭으로 들어왔으면 위치 공유(전달 완료 → 바로 / 미전송 → 물어본 뒤). 안부 재확인 뒤에 둔다.
    unawaited(LocationShareService.consumePendingTap());
  }

  /// 로컬 알림(`gs_deadman`) 탭 전용 — Android `subject_safety_net` 탭과 동일한 패턴.
  ///
  /// 탭 이전에 [FcmService._captureHeartbeatStateForSafetyNet]이 이미 [FcmService.pendingAlreadyReported]/
  /// [FcmService.pendingReportedTime]을 캡처해 두었으므로, 전송 스킵 시에도 다이얼로그는
  /// "이미 @priorTime에 전달됨"으로 정확히 안내된다.
  Future<void> refreshAndForceSend() async {
    unawaited(_selfCare.confirmIfNeeded());
    final isAls = await _tokenDs.getIsAlsoSubject();
    if (!isAls) return;
    await loadScheduleFromLocal();
    await _reloadHeartbeatState();
    if (!isReportedToday) {
      await HeartbeatService().execute(manual: true, isInteractiveAtTrigger: true);
      await _reloadHeartbeatState();
    }
    unawaited(AppOpenService.report());
    FcmService.consumeSafetyNetHighlightIfPending(
        ok: isReportedToday || isScheduleInFuture);
    // 안부 알림 탭으로 들어왔으면 위치 공유(전달 완료 → 바로 / 미전송 → 물어본 뒤). 안부 재확인 뒤에 둔다.
    unawaited(LocationShareService.consumePendingTap());
  }

  /// SafetyCode 등 외부에서 heartbeat 상태 재로드가 필요할 때 호출
  Future<void> reloadHeartbeatState() => _reloadHeartbeatState();

  Future<void> _reloadHeartbeatState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    _lastHeartbeatDate.value = await _tokenDs.getLastHeartbeatDate() ?? '';
    _lastHeartbeatTime.value = await _tokenDs.getLastHeartbeatTime() ?? '';
  }

  /// 예약시각 경과(Android) + 오늘 미전송이면 heartbeat 자동 전송 (자정 전까지 무조건).
  /// iOS G+S는 시각 조건 없이 "당일 미전송"만 확인.
  /// 자정 경계만이 의미 단위 — 자정 넘어가면 `isReportedToday`가 false로 유지되더라도
  /// `isScheduleInFuture`(다음 예약시각 이전)에 막혀 자연스럽게 다음 날로 넘어간다.
  /// 늦은 전송 성공 시 `_onHeartbeatSent`가 WorkManager를 내일자로 재등록한다.
  ///
  /// **첫 설치(전송 이력 없음) 우회**: `lastHeartbeatDate`가 비어있으면 `isScheduleInFuture`
  /// 가드까지 건너뛰고 즉시 전송한다 (SubjectHomeController와 동일 패턴).
  /// G+S 재설치를 자정 직후에 한 케이스에서 `isScheduleInFuture=true`에 막혀 다음 날
  /// 예약시각까지 첫 heartbeat가 누락되는 갭을 차단. Google Fit 구독 생성, 서버 last_seen
  /// baseline, 등록→heartbeat 파이프라인 검증을 한 번에 처리.
  Future<void> _checkAndSendHeartbeat() async {
    if (isReportedToday) return;
    final hasEverSent = lastHeartbeatDate.isNotEmpty;
    if (hasEverSent && isScheduleInFuture) {
      // 예약시각 이전 — 평소엔 정시까지 대기. 단 전날(이전) 미전송 갭이 있으면
      // 앱을 연 행위가 강한 생존 신호이므로 회복 전송(추가, 정시 슬롯 미소비)을 보낸다.
      //
      // ⚠️ **iOS도 이 가드를 적용한다(2026-08-29 변경). `Platform.isAndroid`를 다시
      // 넣지 말 것.** 예전에 iOS만 예외였던 이유는 "예약시각에 자동 전송할 수단이
      // 없다"였는데, NSE 트리거가 그 전제를 없앴다. 예외를 유지하면 대가가 크다:
      //   · 걸음수가 앱을 연 시각까지만 기록된다. 정시 전송은 last_seen이 오늘이라
      //     트리거가 발사되지 않아 영영 오지 않는다(08-29 실측: 00:22에 열어
      //     43보로 하루가 고정됐다).
      //   · heartbeat의 의미가 "예약시각에 살아 있었다"인데 이른 전송은 그 시점의
      //     생존만 주장하고 그날의 진짜 확인을 무력화한다. 00:22에 열고 03:00에
      //     기기가 꺼지면 보호자 화면은 종일 '정상'이고 미수신 경고도 안 나간다.
      // 트리거가 실패한 날은 예약시각 **이후**에 앱을 열면 이 가드를 통과해 전송된다.
      if (_isRecoveryPending) {
        await HeartbeatService().execute(recovery: true);
      }
      return;
    }
    await _clearStaleScheduledKey();
    // 포그라운드 진입은 화면을 켜고 잠금을 풀어 앱을 연 결과이므로
    // interactive=true가 확정 증거 — 명시 전달.
    final sent = await HeartbeatService()
        .execute(manual: false, isInteractiveAtTrigger: true);
    // 다른 경로(v2·워커)가 보내는 중이라 빠졌으면 그 결과를 잠깐 기다린다 — 바로 다시 읽으면 마커가
    // 아직 비어 카드가 "미전송"(알림 탭 진입이면 빨강 흔들림)으로 보인다(HeartbeatService.waitForInFlightSend).
    if (!sent && HeartbeatService.lastSkippedForInFlight) {
      await HeartbeatService.waitForInFlightSend();
    }
    await _reloadHeartbeatState();
  }

  /// 전날(또는 그 이전) heartbeat 미전송 갭 존재 여부 — 회복 전송 트리거.
  /// lastHeartbeatDate가 오늘도 어제도 아니면 갭. (비어있으면 첫 설치 —
  /// hasEverSent 분기에서 이미 우회되므로 false 반환.)
  bool get _isRecoveryPending {
    final date = lastHeartbeatDate;
    if (date.isEmpty) return false;
    final now = DateTime.now();
    return date != formatYmd(now) &&
        date != formatYmd(now.subtract(const Duration(days: 1)));
  }

  /// Worker가 Doze/OEM 절전으로 중도 종료되면 lastHeartbeatDate는 비어있고
  /// lastScheduledKey만 남아 2차 안전망(앱 복귀 자동 전송)이 dedup 가드에 막혀
  /// 영구히 차단된다. 포그라운드 진입 시 "오늘 미전송인데 오늘자 키가 박혀 있는"
  /// stale 상태를 감지해 정리한다.
  Future<void> _clearStaleScheduledKey() async {
    final lastKey = await _tokenDs.getLastScheduledKey();
    if (lastKey == null || lastKey.isEmpty) return;
    final now = DateTime.now();
    final today =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    if (lastKey.startsWith(today)) {
      debugPrint('[GuardianDashboard] stale lastScheduledKey 정리 ($lastKey)');
      await _tokenDs.clearLastScheduledKey();
    }
  }

  /// G+S(보호자 겸 대상자)인 경우 서버 스케줄 동기화 후 WorkManager + 로컬 안전망 예약
  Future<void> _scheduleHeartbeatIfGS() async {
    final isAls = await _tokenDs.getIsAlsoSubject();
    if (!isAls) return;
    final deviceToken = await _tokenDs.getDeviceToken();
    if (deviceToken == null) return;
    try {
      final data = await DeviceRemoteDatasource().getMyDevice(deviceToken);
      final hour = data['heartbeat_hour'] as int? ?? 18;
      final minute = data['heartbeat_minute'] as int? ?? 0;
      final subscriptionActive = data['subscription_active'] as bool? ?? false;
      final count = data['guardian_count'] as int? ?? 0;
      await _tokenDs.saveHeartbeatSchedule(hour, minute);
      await _sub.set(subscriptionActive);
      guardianCount.value = count;
      reachableGuardianCount.value = data['reachable_guardian_count'] as int?;
      applySchedule(hour, minute);
      // G+S 본인의 걸음수 공개 여부(시각 설정 창의 스위치) — 표시용 캐시. 예약과 무관하다.
      await applyShareStepsFromDevice(data);
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(hour, minute);
      } else {
        // iOS: matchDateTimeComponents.time으로 등록된 매일 반복 알림은 재등록이 idempotent.
        // 재설치 시 prefs는 복원되지만 알람은 사라지므로 onInit에서 매번 재단언한다.
        await LocalAlarmService.schedule(hour, minute);
      }
    } catch (_) {
      final (h, m) = await _tokenDs.getHeartbeatSchedule();
      applySchedule(h, m);
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(h, m);
      } else {
        await LocalAlarmService.schedule(h, m);
      }
    }
  }

  /// 대상자 로드. 구독 활성 상태는 [_svc.load]가 /subjects 응답으로
  /// [SubscriptionService.set]을 통해 갱신하므로 별도 동기화가 불필요.
  Future<void> _loadSubjectsAndSubscription({bool force = false}) async {
    await _loadSubjects(force: force);
  }

  /// 로컬에서 G+S 상태 로드 (앱 시작 시)
  Future<void> _loadSubjectState() async {
    final also = await _tokenDs.getIsAlsoSubject();
    isAlsoSubject.value = also;
    if (!also) return;
    inviteCode.value = await _tokenDs.getInviteCode() ?? '';
    await loadScheduleFromLocal();
  }

  /// 전화 버튼 탭 — 해당 대상자를 강조 대상으로 등록
  void onCallTapped(String inviteCode) {
    highlightedInviteCode.value = inviteCode;
  }

  /// 안전확인 완료 시 강조 해제
  void clearHighlight() {
    highlightedInviteCode.value = null;
  }

  Future<void> _loadSubjects({bool force = false}) async {
    isLoading = true;
    try {
      await _svc.load(force: force);
      _mapSubjects();
    } catch (e) {
      AppSnackbar.show('common_error'.tr, 'guardian_error_load_subjects'.tr);
    } finally {
      isLoading = false;
    }
  }

  /// _svc.subjects → subjects 매핑 (ever 콜백 및 직접 호출 공용)
  /// 정렬: 1차 경고 등급순(urgent→warning→caution→info→normal),
  ///       2차 보호자가 연결관리에서 지정한 사용자 순서
  void _mapSubjects() {
    // 구독 만료 시: 리스트(이름)는 그대로 보여주되 **모니터링 시각화만 마스킹**한다 —
    // 모든 카드를 '정상'으로, 걸음수 그래프(7일)를 전부 0으로 표시(경고 등급 변화·활동
    // 노출 차단). /subjects 자체는 정상 호출(연결관리와 공유)하므로 실제값은 캐시에 있고,
    // 재구독 시 _mapSubjects 재실행만으로 즉시 실제값 복원(네트워크 불필요).
    // ※ 실제로 긴급/경고 상태인 대상자도 만료 중엔 '정상'으로 보인다(거짓 안심) —
    //   결제 끊김 시 모니터링을 가리겠다는 의도된 동작(§9.8 참조).
    final locked = !_sub.isActive.value;
    const alertOrder = ['urgent', 'warning', 'caution', 'info', 'normal'];
    final userOrder = _svc.orderIndex;
    final me = _myStatus();
    subjects.value = [
      if (me != null) me,
      ..._svc.subjects.map((s) => SubjectStatus(
          guardianId: s.guardianId,
          userId: s.userId,
          inviteCode: s.inviteCode,
          alias: s.alias,
          phone: s.phone,
          // info(배터리 부족 등 참고용)는 안전확인이 필요한 등급이 아니므로 normal로 취급 —
          // 라벨("안전 확인이 필요합니다")·정렬 우선순위가 정상 카드와 같아진다.
          alertLevel: (locked || s.status == 'info') ? 'normal' : s.status,
          // 만료 시 마지막 확인도 가린다(빈 문자열 → 카드가 그 줄을 그리지 않음, 2026-12-03)
          lastCheck: locked ? '' : _formatLastSeen(s.lastSeen),
          daysInactive: locked ? 0 : s.alertDaysInactive,
          batteryLevel: s.batteryLevel,
          weeklySteps: locked ? List<int?>.filled(7, 0) : s.weeklySteps,
          isDifferentTimezone: s.isDifferentTimezone,
          shareSteps: s.shareSteps,
          masked: locked,
        )),
    ]
      ..sort((a, b) {
        final ai = alertOrder.indexOf(a.alertLevel);
        final bi = alertOrder.indexOf(b.alertLevel);
        final levelCmp = (ai < 0 ? alertOrder.length : ai)
            .compareTo(bi < 0 ? alertOrder.length : bi);
        if (levelCmp != 0) return levelCmp;
        // 내 카드는 순서를 정한 적이 없으면 맨 앞
        final auo = userOrder[a.inviteCode] ?? (a.isSelf ? -1 : 1 << 30);
        final buo = userOrder[b.inviteCode] ?? (b.isSelf ? -1 : 1 << 30);
        return auo.compareTo(buo);
      });
    // 대상자가 줄어 인덱스가 범위를 벗어나면 마지막 카드로 맞춘다 — 벗어난 채면 어느 카드도
    // "현재 카드"가 아니어서 애니메이션이 모두 멈춘다.
    final maxIndex = subjects.isEmpty ? 0 : subjects.length - 1;
    if (currentCardIndex.value > maxIndex) onCardPageChanged(maxIndex);
  }

  /// 내 카드(나를 위한 안부). 등록하지 않았으면 null.
  SubjectStatus? _myStatus() {
    final me = _selfCare.entity.value;
    if (me == null || !me.isRegistered) return null;
    // 구독이 끝난 순간과 서버의 "멈춤" 응답 사이에 틈이 있다 — 그 사이에도 챙기는 중으로 보이지 않게 한다.
    final stopped = me.status == SelfCareStatus.stopped || !_sub.isActive.value;
    final paused = me.status == SelfCareStatus.paused;
    final halted = stopped || paused;
    return SubjectStatus(
      guardianId: -1,
      userId: -1,
      inviteCode: inviteCode.value.isEmpty ? myStepsCacheKey : inviteCode.value,
      alias: _selfCare.displayName,
      alertLevel: (halted || me.level == 'info') ? 'normal' : me.level,
      lastCheck: halted ? '' : _formatLastSeen(me.lastSeen?.toIso8601String()),
      batteryLevel: halted ? null : me.batteryLevel,
      weeklySteps: halted ? const [] : me.weeklySteps,
      // 걸음수 공개 설정은 다른 사람에게 보여 줄지만 정한다 — 내 화면에는 언제나 내 그래프를 보여 준다.
      shareSteps: !halted,
      isSelf: true,
      canSendMessage: !me.isSolo,
      haltedText: !halted
          ? null
          : stopped
              ? switch (me.stopReason) {
                  SelfCareStopReason.trial => 'self_care_stopped_trial'.tr,
                  SelfCareStopReason.subscription => 'self_care_stopped_subscription'.tr,
                  null => '',
                }
              : 'self_care_menu_paused'.tr,
    );
  }

  /// 차트 다이얼로그 오픈 전 30일 데이터 확보.
  /// 캐시 있으면 즉시 true, 없으면 서버 호출 후 캐시. 실패 시 false.
  /// [내 걸음수] — 지금까지의 당일 걸음수를 서버에 올리고 30일 이력을 캐시에 담는다.
  ///
  /// ⚠️ **안부 보고가 아니다.** `HeartbeatService.execute()`를 타지 않는다 —
  /// 그 경로는 (1) 하루 1회 제한에 걸리고, (2) 보호자 전원에게 `manual_report` Push를
  /// 보내며, (3) `lastHeartbeatDate`/`lastScheduledKey`를 찍어 그날 정시 전송을 통째로
  /// 스킵시켜 걸음수가 버튼 누른 시각까지만 기록되게 만든다. 걸음수 확인은 안부 보고와
  /// 별개 사실이므로 전용 엔드포인트(POST /devices/me/steps)만 호출한다.
  ///
  /// 반환: 성공 시 true(차트를 열어도 됨). 권한 거부·전송 실패면 false.
  Future<bool> syncMyStepsAndLoad() async {
    // 걸음수 권한이 없으면 전송하지 않고 권한 요청 다이얼로그만 띄운다.
    // 계속 거부 상태면 탭할 때마다 이 다이얼로그가 다시 뜬다(빈 차트를 보여주지 않는다) —
    // 권한 없이 열어봐야 오늘 막대가 영원히 0이라 사용자가 원인을 알 수 없기 때문.
    if (await _isActivityPermissionDenied()) {
      await _requestActivityPermissionForSteps();
      return false;
    }

    final token = await _tokenDs.getDeviceToken();
    if (token == null) return false;

    // 권한은 있는데 조회가 실패하면(Google Fit 콜드 스타트 등) 0을 보낸다.
    // 서버가 GREATEST로 최댓값만 유지하므로 0은 기존 기록을 덮어쓰지 않는 무해한 값이고,
    // 사용자는 최소한 지난 29일 차트를 볼 수 있다.
    final steps = await HeartbeatService().readTodaySteps() ?? 0;

    try {
      final history = await DeviceRemoteDatasource().syncMySteps(token, steps);
      monthlyStepsCache[myStepsCacheKey] = history;
      return true;
    } catch (_) {
      AppSnackbar.show('common_error'.tr, 'guardian_error_load_step_history'.tr);
      return false;
    }
  }

  /// 걸음수(신체 활동) 권한 거부 여부. 조회 실패는 거부로 보지 않는다(오탐 방지).
  Future<bool> _isActivityPermissionDenied() async {
    try {
      final status = Platform.isAndroid
          ? await Permission.activityRecognition.status
          : await Permission.sensors.status;
      return !status.isGranted;
    } catch (_) {
      return false;
    }
  }

  /// 권한 안내 다이얼로그 → [확인] 시 OS 권한 요청(영구 거부면 앱 설정으로).
  /// 문구는 safety_home과 동일한 키를 재사용한다.
  Future<void> _requestActivityPermissionForSteps() async {
    final proceed = await AppDialog.show<bool>(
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
            child: Text('common_confirm'.tr),
          ),
        ],
      ),
    );
    if (proceed != true) return;

    try {
      if (Platform.isAndroid) {
        final status = await Permission.activityRecognition.status;
        if (status.isPermanentlyDenied) {
          await openAppSettings();
        } else {
          await Permission.activityRecognition.request();
        }
      } else if (Platform.isIOS) {
        final status = await Permission.sensors.status;
        if (status.isPermanentlyDenied || status.isRestricted) {
          await openAppSettings();
        } else {
          await Permission.sensors.request();
        }
      }
    } catch (_) {
      // 권한 요청 실패는 조용히 무시 — 다음 탭에서 다시 시도된다
    }
    // 권한이 새로 허용됐으면 Google Fit 구독을 즉시 선점(fire-and-forget).
    if (!await _isActivityPermissionDenied()) {
      HeartbeatService.warmUpStepSubscription();
    }
  }

  Future<bool> loadMonthlyStepsIfNeeded(SubjectStatus s) async {
    // 내 카드는 [내 걸음수]와 같은 데이터다(지금까지의 걸음수를 올린 뒤 30일을 받는다).
    if (s.isSelf) return syncMyStepsAndLoad();
    // 구독 만료 시: 30일 상세 차트도 걸음수 전부 0으로(서버 호출 없이). 7일 그래프
    // 마스킹과 일관. 재구독 시 ever(isActive)가 캐시를 비워 다음 오픈에 실제값 재조회.
    if (!_sub.isActive.value) {
      monthlyStepsCache[s.inviteCode] = List<int?>.filled(30, 0);
      return true;
    }
    if (monthlyStepsCache.containsKey(s.inviteCode)) return true;
    final token = await _tokenDs.getDeviceToken();
    if (token == null) return false;
    try {
      final history =
          await _subjectDs.getStepHistory(token, s.userId, days: 30);
      monthlyStepsCache[s.inviteCode] = history;
      return true;
    } catch (_) {
      AppSnackbar.show(
          'common_error'.tr, 'guardian_error_load_step_history'.tr);
      return false;
    }
  }

  String _formatLastSeen(String? lastSeen) {
    if (lastSeen == null) return 'guardian_no_check_history'.tr;
    final dt = DateTime.tryParse(lastSeen);
    if (dt == null) return 'guardian_no_check_history'.tr;
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'guardian_last_check_now'.tr;
    if (NumberText.isArabic) {
      if (diff.inHours < 1) return NumberText.trAr('guardian_last_check_minutes', 'minutes', diff.inMinutes);
      if (diff.inHours < 24) return NumberText.trAr('guardian_last_check_hours', 'hours', diff.inHours);
      return NumberText.trAr('guardian_last_check_days', 'days', diff.inDays);
    }
    if (diff.inHours < 1) return 'guardian_last_check_minutes'.trParams({'minutes': diff.inMinutes.toString()});
    if (diff.inHours < 24) return 'guardian_last_check_hours'.trParams({'hours': diff.inHours.toString()});
    return NumberText.tr('guardian_last_check_days', 'days', diff.inDays);
  }

  // highestAlertLevel getter 제거 — 유일한 소비자였던 AppBar 우측 최악등급 배지가
  // 삭제됐다(상단 요약 블록의 등급별 카운터가 전체 분포를 더 정확히 전달).

  /// 안전확인 완료 처리 — 서버 경고 클리어 후 로컬 상태 갱신
  Future<void> confirmSafety(String inviteCode, String nickname) async {
    clearHighlight();
    // 내 카드의 [안전확인 완료] = 내가 괜찮다고 확인
    if (_selfCare.isActive && (inviteCode == this.inviteCode.value || inviteCode == myStepsCacheKey)) {
      await _selfCare.confirm(fromTap: true);
      return;
    }
    try {
      await _svc.clearAlerts(inviteCode);
      AppSnackbar.show(
        '',
        'guardian_safety_confirmed_name'.trParams({'name': nickname}),
      );
    } catch (_) {
      AppSnackbar.show('common_error'.tr, 'guardian_error_clear_alerts'.tr);
    }
  }

  /// 새로고침
  @override
  Future<void> refresh() async {
    await _svc.refresh();
    await _loadSubjects();
    await _selfCare.load();
  }

  /// 대상자 목록을 아직 받지 못해 "없음"인지 알 수 없는가 — 이때 제목은 자리만 비워 둔다.
  bool get isSubjectListPending => subjects.isEmpty && !_svc.hasLoaded.value;

  /// 한 명도 등록하지 않은 사람에게 홈에서 "나를 위한 안부"를 권할지 — 한 명이라도 있으면(나 포함) 보이지 않는다.
  /// 목록을 받기 전에는 보이지 않는다 — 앱을 켤 때 빈 목록 탓에 대상자가 있는 사람에게도 잠깐 떴다(2026-12-19).
  bool get showSelfCareIntro =>
      _selfCare.isSupported && !_selfCare.isRegistered && _svc.hasLoaded.value && subjects.isEmpty;

  Future<void> goToSelfCareSetup() async {
    await AppNav.toNamed<void>(AppRoutes.selfCareSetup);
  }

  /// 내 카드의 [저장된 메시지 보내기]
  Future<void> sendSelfCareMessage() => _selfCare.askAndSendMessage();

  /// 대상자 추가 페이지로 이동 — 연결 완료 시 목록 즉시 갱신
  Future<void> goToAddSubject() async {
    final result = await AppNav.toNamed(AppRoutes.guardianAddSubject);
    if (result == true) {
      await _svc.refresh();
      await _loadSubjects();
    }
  }

  // ── G+S 활성화 ──

  Future<void> enableSubjectFeature() async {
    if (isEnabling.value) return;
    if (!await _activateSubject()) {
      AppSnackbar.show('common_error'.tr, 'gs_enable_failed'.tr,
          position: SnackPosition.TOP);
      return;
    }
    AppSnackbar.show('', 'gs_enabled_message'.tr,
        position: SnackPosition.TOP,
        duration: const Duration(seconds: 2));

    goToSafetyCode();
  }

  /// 내 안부 보내기(G+S)가 켜져 있게 한다 — "나를 위한 안부"를 시작할 때 쓴다. 화면 이동·안내는 하지 않는다.
  Future<bool> ensureSubjectFeature() async {
    if (await _tokenDs.getIsAlsoSubject()) return true;
    return _activateSubject(waitFirstSend: false);
  }

  /// [waitFirstSend]가 false면 첫 안부 전송을 뒤에서 하게 두고 바로 돌아온다 — 통신이 나쁘면 재시도까지
  /// 수십 초가 걸리는데, 나를 위한 안부 등록은 그 결과와 상관이 없다(실패하면 원래대로 다시 보낸다).
  Future<bool> _activateSubject({bool waitFirstSend = true}) async {
    // 재진입 가드: G+S 토글 더블탭 시 enable-subject가 두 번 발사되어
    // 서버가 invite_code를 재발급하면서 첫 응답이 stale해지는 이슈 방지
    if (isEnabling.value) return false;
    isEnabling.value = true;
    try {
      // Lazy Permission — 걸음수·위치 권한은 G+S 활성화 시점에 요청한다.
      // 순수 보호자는 초기 권한 화면에서 두 권한을 요청받지 않았으므로
      // 이 시점이 사실상 up-front 요청 기회다.
      // 거부 시에도 활성화는 계속 진행하며, 안전코드 화면의 경고 위젯이
      // 재요청을 유도한다. 따라서 결과와 무관하게 삼킨다.
      if (Platform.isAndroid) {
        try {
          await Permission.activityRecognition.request();
        } catch (_) {}
        try {
          await Permission.locationWhenInUse.request();
        } catch (_) {}
      } else if (Platform.isIOS) {
        // iOS: Permission.activityRecognition.request()는 시스템 팝업을 띄우지 않음.
        // Permission.sensors.request()가 내부에서 CMMotionActivityManager를 호출해
        // 최초 1회 모션 권한 시스템 팝업을 띄운다.
        try {
          await Permission.sensors.request();
        } catch (_) {}
        try {
          await Permission.locationWhenInUse.request();
        } catch (_) {}
      }

      final deviceToken = await _tokenDs.getDeviceToken();
      if (deviceToken == null) return false;
      final result = await _userDs.enableSubject(deviceToken);
      final code = result['invite_code'] as String;
      final hour = result['heartbeat_hour'] as int? ?? 18;
      final minute = result['heartbeat_minute'] as int? ?? 0;

      // 이전 G+S 세션이 비정상 종료로 남긴 락 잔재가 첫 heartbeat를 차단하지
      // 않도록 활성화 직전에 청소. TTL 30초 자연 해제보다 확실.
      await HeartbeatLockDatasource().clearAll();

      // 로컬 저장
      await _tokenDs.saveIsAlsoSubject(true);
      await _tokenDs.saveInviteCode(code);
      await _tokenDs.saveHeartbeatSchedule(hour, minute);
      isAlsoSubject.value = true;
      inviteCode.value = code;
      applySchedule(hour, minute);

      // Android: WorkManager + 로컬 안전망 등록
      // iOS G+S: 오늘의 안부 확인 메시지 로컬 알림만 등록 (BGTaskScheduler 사용 안 함)
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(hour, minute);
      }
      await LocalAlarmService.schedule(hour, minute);

      // 첫 heartbeat 즉시 전송 — HeartbeatService 내부 dedup으로 중복 전송 방지
      // G+S 활성화는 사용자가 직접 버튼을 탭한 결과이므로 interactive=true 확정.
      final firstSend = _sendFirstHeartbeat();
      if (waitFirstSend) await firstSend;
      return true;
    } catch (_) {
      return false;
    } finally {
      isEnabling.value = false;
    }
  }

  Future<void> _sendFirstHeartbeat() async {
    try {
      await HeartbeatService().execute(isInteractiveAtTrigger: true);
      // 전송 결과를 로컬 Rx에 반영 (SafetyCode 카드가 즉시 보고 상태로 전환)
      await _reloadHeartbeatState();
    } catch (_) {}
  }

  // ── G+S 해제 ──

  /// 내 안전 코드 화면의 [안전 코드 삭제] — 확인 창을 띄우고, 누르면 대상자 기능을 끈다. 끄면 true.
  ///
  /// 창에는 **해당하는 줄만** 보인다(2026-12-18 사용자 결정): 나를 지켜보는 보호자가 있으면 연결이 끊기고 해제 알림이
  /// 간다는 줄(수에는 구독이 끝난 보호자도 넣는다 — 그 연결도 끊긴다), 나를 위한 안부를 등록했으면(멈춤 포함) 그만둔다는
  /// 줄, 그리고 언제나 다시 만들면 새 번호라는 줄(보호자가 있으면 다시 연결해야 한다는 말을 붙인다).
  Future<bool> confirmDeleteSafetyCode() async {
    final guardians = guardianCount.value;
    final lines = <String>[
      if (guardians > 0)
        'gs_delete_line_guardians'.trParams({'count': '$guardians'}),
      if (_selfCare.isRegistered)
        (_selfCare.entity.value?.isSolo ?? false)
            ? 'gs_delete_line_self_care_solo'.tr
            : 'gs_delete_line_self_care'.tr,
      guardians > 0
          ? 'gs_delete_line_new_code_reconnect'.tr
          : 'gs_delete_line_new_code'.tr,
    ];
    final ok = await AppDialog.show<bool>(
      GlassAlertDialog(
        tone: GlowTone.danger,
        title: Text('gs_disable_dialog_title'.tr),
        content: Text(lines.map((l) => '· $l').join('\n')),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: Text('common_cancel'.tr)),
          TextButton(
              onPressed: () => Get.back(result: true),
              child: Text('gs_disable_confirm'.tr)),
        ],
      ),
    );
    if (ok != true) return false;
    return disableSubjectFeature();
  }

  Future<bool> disableSubjectFeature() async {
    try {
      final deviceToken = await _tokenDs.getDeviceToken();
      if (deviceToken == null) return false;
      await _userDs.disableSubject(deviceToken);

      // **순서 중요 (race 차단)**: save를 cancel보다 먼저.
      // 워커 isolate가 마지막 heartbeat 직후 `_rescheduleNextDay`에서 SharedPreferences를
      // reload할 때 `isAlsoSubject=false`를 보고 skip하도록 한다. 반대 순서면
      // worker가 `isAlsoSubject=true`로 읽고 schedule을 재등록하는 race가 생긴다.
      await _tokenDs.saveIsAlsoSubject(false);
      await _tokenDs.saveLastHeartbeatDate('');
      await _tokenDs.saveLastHeartbeatTime('');

      if (Platform.isAndroid) {
        await HeartbeatWorkerService.cancel();
      }
      await LocalAlarmService.cancel();
      // 내 안부를 보내지 않으니 "받을 사람 없음"도 비운다 — 다시 만들면 첫 안부 응답이 새로 적는다.
      await NoReceiverStore.clear();

      // G+S 재활성화 시 이전 락이 남아있으면 첫 heartbeat가 스킵될 수 있음
      await HeartbeatLockDatasource().clearAll();

      isAlsoSubject.value = false;
      inviteCode.value = '';
      guardianCount.value = 0;
      reachableGuardianCount.value = null;
      // 내 안부를 보내지 않으면 나를 위한 안부도 이어갈 수 없어 서버가 함께 지운다
      unawaited(_selfCare.load());
      _lastHeartbeatDate.value = '';
      _lastHeartbeatTime.value = '';

      AppSnackbar.show('', 'gs_disabled_message'.tr,
          position: SnackPosition.TOP,
          duration: const Duration(seconds: 2));
      return true;
    } catch (e) {
      AppSnackbar.show('common_error'.tr, 'gs_disable_failed'.tr,
          position: SnackPosition.TOP);
      return false;
    }
  }

  /// 탈퇴 시 heartbeat 예약 정리 — 설정 컨트롤러가 호출
  Future<void> cancelHeartbeatSchedules() async {
    if (!isAlsoSubject.value) return;
    if (Platform.isAndroid) {
      await HeartbeatWorkerService.cancel();
    }
    await LocalAlarmService.cancel();
  }

  /// G+S 활성 상태에서 안전 코드 확인 페이지로 이동.
  /// invite_code를 arguments로 함께 전달해 SafetyCode가 SharedPreferences의
  /// reload 타이밍 이슈(iOS 특히)와 무관하게 즉시 화면에 표시할 수 있게 한다.
  void goToSafetyCode() {
    Get.toNamed(AppRoutes.safetyHome, arguments: {
      'role': HomeRole.guardianSubject,
      'deviceData': {
        'invite_code': inviteCode.value,
        'heartbeat_hour': heartbeatHour.value,
        'heartbeat_minute': heartbeatMinute.value,
        'subscription_active': isSubscriptionActive.value,
        'guardian_count': guardianCount.value,
        'reachable_guardian_count': reachableGuardianCount.value,
      },
    });
  }

  /// 탈퇴 시 Dashboard Rx 상태 초기화 — Dashboard는 permanent로 등록되어
  /// 탈퇴 후 `FirstRunEntry.start()`로 처음 화면에 돌아가도 인스턴스가 살아있으므로, 재가입 시
  /// 이전 G+S 상태가 남아있지 않도록 명시적으로 리셋한다.
  /// ([cancelHeartbeatSchedules]는 WorkManager/LocalAlarm 취소만 담당)
  void resetSubjectState() {
    isAlsoSubject.value = false;
    inviteCode.value = '';
    guardianCount.value = 0;
    reachableGuardianCount.value = null;
    _lastHeartbeatDate.value = '';
    _lastHeartbeatTime.value = '';
    // 탈퇴/재설정 — 영속값은 TokenLocalDatasource.clear()가 false로 저장하므로
    // 여기선 Rx만 즉시 반영(다음 계정이 잠금 상태로 시작).
    _sub.isActive.value = false;
    subjects.clear();
    highlightedInviteCode.value = null;
  }
}

/// 대상자 상태 모델
class SubjectStatus {
  final int guardianId;
  final int userId;
  final String inviteCode;
  final String alias;
  /// 보호자가 직접 입력한 연락처 (로컬 전용, 선택 입력). 구독 만료 마스킹 대상 아님.
  final String? phone;
  final String alertLevel; // normal, caution, warning, urgent
  final String lastCheck;
  final int daysInactive;
  final int? batteryLevel;
  /// 최근 7일 걸음수. index 0 = 6일 전, index 6 = 오늘.
  /// null = 등록 전, 0 = heartbeat 없음, >0 = 실제 걸음수.
  final List<int?> weeklySteps;
  /// 대상자 시간대가 이 기기와 시차가 달라 막대 날짜가 보호자 날짜와 어긋남 → 차트 라벨에 '현지 기준'.
  final bool isDifferentTimezone;
  /// 대상자가 걸음수를 보여 주는가. false면 카드가 그래프 대신 활동량 애니메이션을 그리고
  /// 30일 그래프·걸음수 알림 카드를 숨긴다(표시만 — weeklySteps는 라벨 계산에 그대로 쓴다).
  final bool shareSteps;
  /// 구독 만료로 표시값을 가린 카드인가. 걸음수 비공개 카드는 가려진 0으로 등급을 매기면 "운동 필요"
  /// 기지개가 실제 판정처럼 보이므로, 이때는 등급과 무관하게 "수집 중" 발자국만 그린다.
  final bool masked;

  /// 내 카드(나를 위한 안부)인가 — 전화 대신 저장된 메시지를 보내고, [안전확인 완료]는 내가 나를 확인한다.
  final bool isSelf;

  /// 내 카드에 [저장된 메시지 보내기]를 두는가 — 연락받을 분 없이 쓰면 두지 않는다.
  final bool canSendMessage;

  /// 내 카드가 멈춰 있으면 그 이유 한 줄(비어 있을 수 있다). null이면 챙기는 중.
  final String? haltedText;

  bool get isHalted => haltedText != null;

  const SubjectStatus({
    required this.guardianId,
    required this.userId,
    required this.inviteCode,
    required this.alias,
    this.phone,
    required this.alertLevel,
    required this.lastCheck,
    this.daysInactive = 0,
    this.batteryLevel,
    this.weeklySteps = const [],
    this.isDifferentTimezone = false,
    this.shareSteps = true,
    this.masked = false,
    this.isSelf = false,
    this.canSendMessage = false,
    this.haltedText,
  });

  bool get isNormal => alertLevel == 'normal';
  bool get isCaution => alertLevel == 'caution';
  bool get isWarning => alertLevel == 'warning';
  bool get isUrgent => alertLevel == 'urgent';

  /// 기본 활동량 라벨 (7일 기준)
  String get activityLabel => activityLabelFor(weeklySteps);

  /// 걸음수 배열(7일 또는 30일)을 받아 활동량 라벨 산출.
  /// · 경고 등급(caution/warning/urgent) → "안전 확인이 필요합니다" (접두어 없음)
  /// · 그 외에는 모두 "활동량 : <판정>" 형태로 반환
  ///   - 유효 샘플 3건 미만 → "데이터 수집 중"
  ///   - 평균 ≥ 6000 → "아주 활동적"
  ///   - 평균 ≥ 3000 → "활동적"
  ///   - 그 외       → "운동 필요"
  String activityLabelFor(List<int?> steps) {
    if (!isNormal) return 'guardian_safety_needed'.tr;
    // 구독 만료로 가린 카드: 가려진 0으로 판정하면 "운동 필요"가 실제 판정처럼 보이므로 "7일 활동량"만 남긴다
    if (masked) return 'guardian_activity_prefix_7d'.tr;
    // 카드는 7일 평균 — 라벨이 기간을 밝힌다("7일 활동량 : 활동적", 2026-12-11). 보호자 Push는 그날 값("오늘 활동량")
    return activityLabelFromSteps(steps, prefixKey: 'guardian_activity_prefix_7d');
  }
}

/// 활동량 등급 — 라벨 문구와 걸음수 비공개 카드의 애니메이션이 같은 판정을 쓴다.
enum ActivityTier { collecting, needsExercise, active, veryActive }

/// 걸음수 배열(7일 또는 30일) → 활동량 등급.
///
/// ⚠️ **기준값(6000·3000)은 서버와 같아야 한다** — 서버 `services/activity_level.py`가 걸음수 비공개
/// 대상자의 보호자 Push에 같은 기준을 **그날 걸음수**로 적용한다("오늘 활동량 : 활동적", 2026-12-11).
/// 카드는 7일 평균("7일 활동량")이라 같은 날 둘의 등급이 다를 수 있다(의도). 기준값을 바꿀 땐 두 곳을 함께.
/// null(가입 전 날)은 제외, 0(기록 없는 날)은 유효값으로 센다.
ActivityTier activityTierFromSteps(List<int?> steps) {
  final valid = steps.whereType<int>().toList();
  if (valid.length < 3) return ActivityTier.collecting;
  final avg = valid.reduce((a, b) => a + b) / valid.length;
  if (avg >= 6000) return ActivityTier.veryActive;
  if (avg >= 3000) return ActivityTier.active;
  return ActivityTier.needsExercise;
}

/// 그날 걸음수 하나 → 활동량 등급 — 서버 `activity_level.daily_activity_tier`와 같은 기준(6000·3000).
/// 걸음수 비공개 대상자의 알림 목록 '정보' 카드가 보호자 Push("오늘 활동량 : 활동적")와 같은 등급을 보이게 한다.
/// null·0 이하는 null — 서버도 그날은 등급 없이 정형 문구를 보낸다.
ActivityTier? dailyActivityTier(int? steps) {
  if (steps == null || steps <= 0) return null;
  if (steps >= 6000) return ActivityTier.veryActive;
  if (steps >= 3000) return ActivityTier.active;
  return ActivityTier.needsExercise;
}

/// "오늘 활동량 : 아주 활동적" — 서버 `activity_body`와 글자까지 같은 모양(구분자 표 동일). 등급이 없으면 null.
String? todayActivityLabel(int? steps) {
  final key = switch (dailyActivityTier(steps)) {
    ActivityTier.veryActive => 'guardian_activity_very_active',
    ActivityTier.active => 'guardian_activity_active',
    ActivityTier.needsExercise => 'guardian_activity_needs_exercise',
    _ => null,
  };
  if (key == null) return null;
  return '${'guardian_activity_prefix_today'.tr}${labelSeparator(koSpaced: true)}${key.tr}';
}

/// 경고 등급과 무관하게 걸음수 배열만으로 활동량 라벨 산출.
/// [SubjectStatus.activityLabelFor]와 [내 걸음수] 다이얼로그가 공유한다 —
/// 본인에게는 대상자 카드 같은 경고 등급 개념이 없어 등급 분기 없이 이 함수만 쓴다.
/// [prefixKey]: 카드는 `guardian_activity_prefix_7d`("7일 활동량"), 30일 차트·[내 걸음수]는 기본값
/// ("활동량" + 뒤에 "(30일간의 평균 활동량)").
String activityLabelFromSteps(List<int?> steps,
    {String prefixKey = 'guardian_activity_prefix'}) {
  final prefix = '${prefixKey.tr}${labelSeparator(koSpaced: true)}';
  final key = switch (activityTierFromSteps(steps)) {
    ActivityTier.collecting => 'guardian_activity_collecting',
    ActivityTier.veryActive => 'guardian_activity_very_active',
    ActivityTier.active => 'guardian_activity_active',
    ActivityTier.needsExercise => 'guardian_activity_needs_exercise',
  };
  return '$prefix${key.tr}';
}

/// 30일 활동량 라벨 뒤에 붙는 "(30일간의 평균 활동량)" — 수집 중이면 평균이 없으므로 null.
/// 괄호는 번역 값이 갖고(ja·zh 전각), 앞 공백만 여기서 정한다 — 한국어·일본어·중국어는 붙여 쓴다.
String? activityAverageNote30d(List<int?> steps) {
  if (activityTierFromSteps(steps) == ActivityTier.collecting) return null;
  final lang = Get.locale?.languageCode;
  final spaced = !(lang == 'ko' || lang == 'ja' || lang == 'zh');
  return '${spaced ? ' ' : ''}${'guardian_activity_avg_30d'.tr}';
}
