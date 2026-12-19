import 'dart:async';

import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/data/datasources/local/nickname_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/saved_location_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/subject_order_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/subject_phone_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/subject_remote_datasource.dart';

/// 보호자 대상자 목록 공유 서비스
/// Dashboard / ConnectionManagement / Settings 가 공통으로 사용
/// 한 번 로드된 데이터를 공유하여 중복 API 호출 방지
class GuardianSubjectService extends GetxService {
  final _tokenDs = TokenLocalDatasource();
  final _nicknameDs = NicknameLocalDatasource();
  final _phoneDs = SubjectPhoneLocalDatasource();
  final _orderDs = SubjectOrderLocalDatasource();
  final _locationDs = SavedLocationLocalDatasource();
  final _subjectDs = SubjectRemoteDatasource();

  /// 보호자가 지정한 invite_code 표시 순서 인덱스 (정렬 키)
  /// 저장된 순서에 없는 신규 대상자는 끝에 배치
  final orderIndex = <String, int>{}.obs;

  /// 저장된 표시 순서 — 대상자가 아닌 코드(나를 위한 안부의 내 카드)도 들어 있을 수 있어 그대로 보존한다.
  List<String> _savedOrder = const [];

  final subjects = <SubjectItem>[].obs;
  final maxSubjects = 5.obs;
  final canAddMore = true.obs;
  final isLoading = false.obs;

  /// 목록을 서버에서 한 번이라도 받았는가 — 빈 [subjects]가 "아직 모름"인지 "정말 없음"인지 가른다.
  final hasLoaded = false.obs;

  DateTime? _lastFetched;
  static const _cacheDuration = Duration(minutes: 2);

  bool get isFresh =>
      _lastFetched != null &&
      DateTime.now().difference(_lastFetched!) < _cacheDuration;

  /// 진행 중인 조회. force가 아닌 호출은 새로 보내지 않고 이것을 함께 기다린다.
  Future<void>? _inflight;

  /// 대상자 목록 로드 (캐시 유효 시 API 미호출)
  ///
  /// force가 아니면 이미 진행 중인 조회에 합류한다 — 알림 탭 판단([hasTodayNotificationsHint])이
  /// 대시보드 첫 조회와 겹쳐도 `/subjects`가 두 번 나가지 않게 하기 위함.
  /// force 호출(푸시 수신 직후 갱신 등)은 기존대로 항상 새로 조회한다.
  Future<void> load({bool force = false}) {
    if (!force && isFresh) return Future.value();
    final running = _inflight;
    if (!force && running != null) return running;
    final f = _fetch();
    _inflight = f;
    // whenComplete가 만드는 파생 future는 쓰지 않는다 — 오류는 반환한 f로 호출부가 받는다.
    f.whenComplete(() {
      if (identical(_inflight, f)) _inflight = null;
    }).ignore();
    return f;
  }

  /// 오늘 알림 목록에 카드가 하나라도 있을 것인가 — 서버 알림 목록을 따로 조회하지 않고
  /// 대상자 목록(`/subjects`)만으로 추정한다. 보호자가 **어제 온** 알림을 오늘 탭했을 때
  /// 빈 알림 페이지로 보내지 않기 위해 쓴다.
  ///
  /// 근거(서버): 정상 안부마다 그날 목록에 '안부 확인' 카드가 저장되고(last_seen 갱신),
  /// 긴급·미수신 경고는 진행 중 경고(status ≠ normal)를 만든다. 서버 목록은 기기 시간 0시
  /// 이후만 돌려주므로 last_seen도 기기 시간 날짜로 비교한다.
  ///
  /// 조회에 실패하면(캐시가 신선하지 않으면) true — 오늘 긴급 알림을 가리는 것보다
  /// 빈 화면을 보여 주는 쪽이 안전하다.
  Future<bool> hasTodayNotificationsHint() async {
    try {
      await load().timeout(const Duration(seconds: 8));
    } catch (_) {}
    if (!isFresh) return true;
    final now = DateTime.now();
    for (final s in subjects) {
      if (!s.isNormal) return true;
      final seen = DateTime.tryParse(s.lastSeen ?? '')?.toLocal();
      if (seen != null &&
          seen.year == now.year &&
          seen.month == now.month &&
          seen.day == now.day) {
        return true;
      }
    }
    return false;
  }

  Future<void> _fetch() async {
    final deviceToken = await _tokenDs.getDeviceToken();
    if (deviceToken == null) return;

    isLoading.value = true;
    try {
      // 정리 대상은 요청 **전에** 있던 코드만 — 요청 중 대상자 추가 화면이 막 저장한 연락처를
      // 이전 목록 기준으로 지우지 않게 한다.
      final phoneCodesBefore = (await _phoneDs.getAll()).keys.toSet();
      final locationCodesBefore = (await _locationDs.getAll()).keys.toSet();
      final nicknameCodesBefore = (await _nicknameDs.getAll()).keys.toSet();
      final data = await _subjectDs.getSubjects(deviceToken);
      final nicknames = await _nicknameDs.getAll();
      final phones = await _phoneDs.getAll();
      final savedOrder = await _orderDs.getOrder();

      final loaded = (data['subjects'] as List<dynamic>? ?? [])
          .map((s) => s as Map<String, dynamic>)
          .map((s) {
        final inviteCode = s['invite_code'] as String? ?? '';
        final rawWeekly = (s['weekly_steps'] as List?) ?? const [];
        final weeklySteps = rawWeekly
            .map((e) => e == null ? null : (e as num).toInt())
            .toList();
        return SubjectItem(
          guardianId: s['guardian_id'] as int,
          userId: s['user_id'] as int,
          inviteCode: inviteCode,
          alias: nicknames[inviteCode] ?? inviteCode,
          phone: phones[inviteCode],
          lastSeen: s['last_seen'] as String?,
          status: s['status'] as String? ?? 'normal',
          alertDaysInactive:
              (s['alert'] as Map<String, dynamic>?)?['days_inactive'] as int? ??
                  0,
          deviceId: s['device_id'] as String?,
          heartbeatHour: s['heartbeat_hour'] as int? ?? 18,
          heartbeatMinute: s['heartbeat_minute'] as int? ?? 0,
          batteryLevel: s['battery_level'] as int?,
          weeklySteps: weeklySteps,
          utcOffsetMinutes: s['utc_offset_minutes'] as int?,
          // 구버전 서버(필드 없음)는 공개로 본다 — 서버 기본값과 같다.
          shareSteps: s['share_steps'] as bool? ?? true,
        );
      }).toList();

      // 저장된 순서 적용 — 저장된 invite_code 먼저(저장된 순서대로),
      // 그 외 신규 대상자는 서버 응답 순서대로 뒤에 배치
      final orderRank = <String, int>{
        for (int i = 0; i < savedOrder.length; i++) savedOrder[i]: i,
      };
      loaded.sort((a, b) {
        final ai = orderRank[a.inviteCode];
        final bi = orderRank[b.inviteCode];
        if (ai != null && bi != null) return ai.compareTo(bi);
        if (ai != null) return -1;
        if (bi != null) return 1;
        return 0;
      });

      _savedOrder = savedOrder;
      subjects.value = loaded;
      _rebuildOrderIndex();
      // 목록을 넣은 뒤에 켠다 — 먼저 켜면 그 사이 빈 목록이 "없음"으로 읽힌다.
      if (data['subjects'] is List) hasLoaded.value = true;

      // 서버 목록에서 사라진 대상자(다른 기기·서버에서 해제 등)의 연락처·저장 위치 정리.
      // 응답에 목록이 실제로 있을 때만 — 형식이 어긋난 응답으로 전부 지우지 않게.
      if (data['subjects'] is List) {
        final current = loaded.map((s) => s.inviteCode).toSet();
        await _phoneDs.removeAll(phoneCodesBefore.difference(current));
        await _locationDs.removeAll(locationCodesBefore.difference(current));
        // 닉네임도 같이 정리한다(2026-12-18) — 대상자가 안전 코드를 지우면 다시 만들 때 **새 번호**라 옛 닉네임은
        // 다시 쓰이지 않는다. 내 안전 코드(G+S)는 대상자 목록에 없으므로 빼고 지운다.
        final myCode = await _tokenDs.getInviteCode() ?? '';
        await _nicknameDs.removeAll(
            nicknameCodesBefore.difference(current).difference({myCode}));
      }

      maxSubjects.value = data['max_subjects'] as int? ?? 5;
      canAddMore.value = data['can_add_more'] as bool? ?? true;

      // 구독 상태 동기화 (추가 API 호출 없이 /subjects 응답에서 처리).
      // 단일 소스 SubscriptionService.set으로 일원화 — 활성 세션 중 서버가 만료를
      // 반환하면 isActive Rx가 즉시 false로 떨어져 대시보드/알림이 잠긴다.
      final subscriptionActive = data['subscription_active'] as bool? ?? false;
      if (Get.isRegistered<SubscriptionService>()) {
        await Get.find<SubscriptionService>().set(subscriptionActive);
      } else {
        await _tokenDs.saveSubscriptionActive(subscriptionActive);
      }

      _lastFetched = DateTime.now();

      // 별칭 서버 동기화 — 응답을 기다리지 않는다(실패해도 화면·기능 영향 없음).
      // 앱 업데이트 후 첫 진입의 백필과, 이전 전송 실패의 재시도가 여기서 처리된다.
      unawaited(syncAliasesIfChanged());
    } catch (_) {
      // 호출부에서 에러 처리
    } finally {
      isLoading.value = false;
    }
  }

  /// 로컬 별칭 맵이 마지막 동기화 스냅샷과 다르면 서버에 올린다.
  ///
  /// 서버는 이 값을 보호자 Push 본문에 "누구의 알림인지"를 붙이는 데만 쓰며,
  /// 없으면 기존 정형 문구로 나간다 — 따라서 이 호출은 **절대 예외를 던지지
  /// 않고**(fire-and-forget) 실패 시 스냅샷을 갱신하지 않아 다음 기회에 자동
  /// 재시도된다. 스냅샷 비교 하나로 백필·개별 저장·재시도가 모두 커버된다.
  Future<void> syncAliasesIfChanged() async {
    try {
      final current = await _nicknameDs.getAll();
      final synced = await _nicknameDs.getSyncedSnapshot();
      if (synced != null && _sameAliases(current, synced)) return;
      if (current.isEmpty) {
        // 올릴 게 없으면 전송 없이 스냅샷만 맞춰 매 로드마다 재시도하지 않게 한다.
        await _nicknameDs.saveSyncedSnapshot(current);
        return;
      }
      final deviceToken = await _tokenDs.getDeviceToken();
      if (deviceToken == null) return;
      await _subjectDs.syncAliases(deviceToken, current);
      await _nicknameDs.saveSyncedSnapshot(current);
    } catch (_) {
      // 무시 — 스냅샷 미갱신 상태로 남아 다음 load()에서 재시도된다.
    }
  }

  bool _sameAliases(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      if (b[e.key] != e.value) return false;
    }
    return true;
  }

  /// 캐시 무효화 후 강제 갱신
  Future<void> refresh() async {
    _lastFetched = null;
    await load(force: true);
  }

  /// 특정 대상자 별칭 로컬 업데이트
  void updateAlias(String inviteCode, String alias) {
    final idx = subjects.indexWhere((s) => s.inviteCode == inviteCode);
    if (idx == -1) return;
    subjects[idx] = subjects[idx].copyWith(alias: alias);
  }

  /// 특정 대상자 연락처 로컬 업데이트 (null 허용 — 연락처 삭제).
  /// copyWith는 `phone ?? this.phone` 패턴이라 null로 명시 초기화가 불가능해
  /// 직접 재구성한다.
  void updatePhone(String inviteCode, String? phone) {
    final idx = subjects.indexWhere((s) => s.inviteCode == inviteCode);
    if (idx == -1) return;
    final s = subjects[idx];
    subjects[idx] = SubjectItem(
      guardianId: s.guardianId,
      userId: s.userId,
      inviteCode: s.inviteCode,
      alias: s.alias,
      phone: phone,
      lastSeen: s.lastSeen,
      status: s.status,
      alertDaysInactive: s.alertDaysInactive,
      deviceId: s.deviceId,
      heartbeatHour: s.heartbeatHour,
      heartbeatMinute: s.heartbeatMinute,
      batteryLevel: s.batteryLevel,
      weeklySteps: s.weeklySteps,
      utcOffsetMinutes: s.utcOffsetMinutes,
      shareSteps: s.shareSteps,
    );
  }

  /// 보호자가 드래그 앤 드롭으로 지정한 순서를 적용 + 로컬 저장
  /// [orderedInviteCodes]는 표시할 invite_code 전체 목록을 새 순서로 전달
  Future<void> reorder(List<String> orderedInviteCodes) async {
    final byCode = {for (final s in subjects) s.inviteCode: s};
    final reordered = <SubjectItem>[
      for (final code in orderedInviteCodes)
        if (byCode.containsKey(code)) byCode.remove(code)!,
    ];
    // 누락된 항목(이론상 없음)은 끝에 보존
    reordered.addAll(byCode.values);
    // orderIndex를 먼저 갱신해야 subjects.value 할당으로 즉시 발화되는
    // dashboard ever 콜백이 새 인덱스를 읽는다 (GetX의 RxList notify는 동기)
    _savedOrder = [
      ...orderedInviteCodes,
      for (final s in reordered)
        if (!orderedInviteCodes.contains(s.inviteCode)) s.inviteCode,
    ];
    _rebuildOrderIndex(source: reordered);
    subjects.value = reordered;
    await _orderDs.saveOrder(_savedOrder);
  }

  /// 저장된 순서 먼저, 거기 없는 신규 대상자는 목록 순서대로 뒤에.
  void _rebuildOrderIndex({List<SubjectItem>? source}) {
    final codes = <String>{..._savedOrder, for (final s in source ?? subjects) s.inviteCode};
    var i = 0;
    orderIndex.value = {for (final code in codes) code: i++};
  }

  /// 특정 대상자 경고 해제 — 서버 API 호출 후 로컬 캐시 갱신
  Future<void> clearAlerts(String inviteCode) async {
    final idx = subjects.indexWhere((s) => s.inviteCode == inviteCode);
    if (idx == -1) return;

    final deviceToken = await _tokenDs.getDeviceToken();
    if (deviceToken == null) return;

    await _subjectDs.clearAllAlerts(deviceToken, subjects[idx].userId);

    // 로컬 캐시 즉시 반영 → ever() 콜백 자동 실행
    subjects[idx] = subjects[idx].copyWith(status: 'normal');
    subjects.refresh();
  }

  /// 특정 대상자 제거
  void removeByGuardianId(int guardianId) {
    final removed = {for (final s in subjects) if (s.guardianId == guardianId) s.inviteCode};
    subjects.removeWhere((s) => s.guardianId == guardianId);
    _savedOrder = [for (final code in _savedOrder) if (!removed.contains(code)) code];
    // 서버가 마지막에 내려준 can_add_more(=false)가 남아 삭제 후에도
    // [+] 버튼이 숨겨지던 문제 — 한 명이 빠졌으니 한도 기준으로 재계산
    canAddMore.value = subjects.length < maxSubjects.value;
    _rebuildOrderIndex();
    // 저장된 순서에서 사라진 invite_code도 정리
    _orderDs.saveOrder(orderIndex.keys.toList());
    _lastFetched = null; // 다음 로드 시 서버 반영
  }

  /// 탈퇴 시 인메모리 캐시 전체 초기화 — permanent 등록이라 컨트롤러 해제
  /// 이후에도 이전 계정 대상자 목록이 남아 새 계정에 보일 수 있는 문제 방지
  void clearCache() {
    hasLoaded.value = false;
    subjects.clear();
    maxSubjects.value = 5;
    canAddMore.value = true;
    orderIndex.clear();
    _savedOrder = const [];
    _lastFetched = null;
  }
}

class SubjectItem {
  final int guardianId;
  final int userId;
  final String inviteCode;
  final String alias;
  /// 보호자가 직접 입력한 연락처 (로컬 전용, 선택 입력).
  /// null/빈 문자열이면 전화 버튼 탭 시 시스템 연락처 선택 화면으로 폴백.
  final String? phone;
  final String? lastSeen;
  final String status;
  final int alertDaysInactive;
  final String? deviceId;
  final int heartbeatHour;
  final int heartbeatMinute;
  final int? batteryLevel;
  /// 최근 7일 걸음수. index 0 = 6일 전, index 6 = 오늘.
  /// null = 등록 전 날짜 (빈 막대), 0 = heartbeat 없음, >0 = 실제 걸음수.
  final List<int?> weeklySteps;
  /// 걸음수 날짜를 나눈 대상자 시간대의 지금 UTC 시차(분). 구버전 서버면 null.
  /// 보호자 기기 시차와 다르면 차트 라벨에 '현지 기준'을 붙인다.
  final int? utcOffsetMinutes;
  /// 대상자가 걸음수를 보호자에게 보여 주는가(서버 users.share_steps).
  /// false면 카드가 그래프 대신 활동량 라벨+애니메이션을 그리고, 걸음수 알림 카드를 숨긴다.
  /// ⚠️ 표시만 바꾼다 — weeklySteps는 그대로 온다(활동량 라벨 계산용).
  final bool shareSteps;

  const SubjectItem({
    required this.guardianId,
    required this.userId,
    required this.inviteCode,
    required this.alias,
    this.phone,
    this.lastSeen,
    required this.status,
    this.alertDaysInactive = 0,
    this.deviceId,
    this.heartbeatHour = 18,
    this.heartbeatMinute = 0,
    this.batteryLevel,
    this.weeklySteps = const [],
    this.utcOffsetMinutes,
    this.shareSteps = true,
  });

  /// 대상자 시간대가 이 기기와 시차가 달라 걸음수 막대의 날짜가 보호자 날짜와 어긋나는가.
  bool get isDifferentTimezone =>
      utcOffsetMinutes != null &&
      utcOffsetMinutes != DateTime.now().timeZoneOffset.inMinutes;

  bool get isNormal => status == 'normal';

  SubjectItem copyWith({
    String? alias,
    String? phone,
    String? status,
    int? heartbeatHour,
    int? heartbeatMinute,
    List<int?>? weeklySteps,
  }) {
    return SubjectItem(
      guardianId: guardianId,
      userId: userId,
      inviteCode: inviteCode,
      alias: alias ?? this.alias,
      phone: phone ?? this.phone,
      lastSeen: lastSeen,
      status: status ?? this.status,
      alertDaysInactive: alertDaysInactive,
      deviceId: deviceId,
      heartbeatHour: heartbeatHour ?? this.heartbeatHour,
      heartbeatMinute: heartbeatMinute ?? this.heartbeatMinute,
      batteryLevel: batteryLevel,
      weeklySteps: weeklySteps ?? this.weeklySteps,
      utcOffsetMinutes: utcOffsetMinutes,
      shareSteps: shareSteps,
    );
  }
}
