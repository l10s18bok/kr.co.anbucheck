import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/utils/local_date_text.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/marked_text.dart';
import 'package:anbucheck/app/core/widgets/self_care_send_dialog.dart';
import 'package:anbucheck/app/data/datasources/local/self_care_local_datasource.dart';
import 'package:anbucheck/app/data/models/self_care_model.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// "나를 위한 안부"(셀프케어)의 앱 전체 공유 상태.
///
/// - [entity]가 `null`이면 **아직 모름**(서버가 지원하지 않거나 한 번도 조회하지 못함) — 들어가는 곳을 모두 숨긴다.
/// - 내 카드는 [GuardianSubjectService.subjects]에 넣지 않는다. 그 목록은 별칭 동기화·연락처 정리·연결 해제의
///   기준이라 나를 섞으면 실제 연결이 망가진다. 홈·연결 화면이 **그릴 때만** 합친다.
/// - ⚠️ 확인([confirm])은 안부 보고(heartbeat)와 **별개 경로**다. `HeartbeatService`·오늘 보냈다는 표시·보류 큐·
///   예약을 건드리지 않는다.
class SelfCareService extends GetxService {
  SelfCareService(SelfCareRepository repository, this._localDs)
      : _getUseCase = GetSelfCareUseCase(repository),
        _saveUseCase = SaveSelfCareUseCase(repository),
        _confirmUseCase = ConfirmSelfCareUseCase(repository),
        _sendMessageUseCase = SendSelfCareMessageUseCase(repository),
        _draftUseCase = SelfCareDraftUseCase(repository);

  final SelfCareLocalDatasource _localDs;
  final GetSelfCareUseCase _getUseCase;
  final SaveSelfCareUseCase _saveUseCase;
  final ConfirmSelfCareUseCase _confirmUseCase;
  final SendSelfCareMessageUseCase _sendMessageUseCase;
  final SelfCareDraftUseCase _draftUseCase;

  final entity = Rxn<SelfCareEntity>();

  /// 알림을 눌러 확인하려 했는데 서버가 아직 받지 못함 — 안부 홈이 "아직 확인되지 않았습니다"를 보여 준다.
  final confirmFailed = false.obs;

  /// 이 휴대폰의 알림이 꺼져 있는가 — 매일 묻는 알림을 볼 수 없으므로 수정 화면에서 알려 준다.
  final notificationsOff = false.obs;

  /// 본인이 고칠 것이 있는가 — 연결 화면 내 카드의 편집 버튼에 주황 점만 붙인다(안내 창은 띄우지 않는다).
  bool get needsAttention => (entity.value?.hasContactIssue ?? false) || notificationsOff.value;

  /// 서버가 켜 둔 연락 방법과 나라 목록(마지막으로 받은 값)
  SelfCareOptions options = const SelfCareOptions();

  /// 서버가 이 기능을 지원하는가 — 들어가는 곳(홈 상자·설정 메뉴·내 코드 창)을 보일지 정한다.
  bool get isSupported => entity.value != null;
  bool get isRegistered => entity.value?.isRegistered ?? false;
  bool get isActive => entity.value?.isActive ?? false;

  /// 지금 쓰고 있는가(멈춤 포함, 만료 제외) — 안전 코드 화면의 버튼 판정에 쓴다.
  bool get isInUse {
    final status = entity.value?.status;
    return status == SelfCareStatus.active || status == SelfCareStatus.paused;
  }

  /// 내 카드 이름 — "길동 (나)". 연락받을 분 없이 쓰면 닉네임을 받지 않으므로 "나".
  String get displayName {
    final name = entity.value?.nickname ?? '';
    return name.isEmpty ? 'self_care_me'.tr : 'self_care_me_name'.trParams({'name': name});
  }

  Future<SelfCareService> init() async {
    final cached = _fromCache(await _localDs.getCache());
    options = cached?.options ?? options;
    entity.value = cached;
    return this;
  }

  // ── 조회 ──

  Future<void>? _inflight;

  Future<void> load() => _inflight ??= _fetch().whenComplete(() => _inflight = null);

  Future<void> _fetch() async {
    try {
      notificationsOff.value = !(await Permission.notification.status).isGranted;
    } catch (_) {}
    try {
      await apply(await _getUseCase());
    } on SelfCareException catch (e) {
      // 서버가 지원하지 않음 → 숨긴다. 그 밖의 실패(통신 등)는 마지막 값을 그대로 둔다.
      if (e.error == SelfCareError.unsupported) {
        entity.value = null;
        await _localDs.clearAll();
      }
    } catch (e) {
      debugPrint('[SelfCare] 조회 실패: $e');
    }
  }

  /// 서버가 돌려준 값을 화면에 반영한다(등록·수정 응답 포함).
  Future<void> apply(SelfCareEntity value) async {
    options = value.options ?? options;
    if (!value.isActive) {
      // 그만두거나 멈췄으면 전하지 못한 확인도 더는 의미가 없다 — 안부 홈에 "아직 확인되지 않았습니다"가 남지 않게.
      _retryTimer?.cancel();
      confirmFailed.value = false;
    }
    entity.value = value;
    await _localDs.saveCache(_toCache(value, options));
  }

  /// 탈퇴 — 이 기기에 남은 값을 모두 지운다.
  Future<void> reset() async {
    _retryTimer?.cancel();
    _subscriptionWorker?.dispose();
    _subscriptionWorker = null;
    confirmFailed.value = false;
    entity.value = null;
    await _localDs.clearAll();
  }

  // ── 확인("괜찮아요") ──

  static DateTime? _tapNotedAt;

  /// 안부 알림을 눌러 앱이 열렸다는 표시. 실제 처리는 [confirmIfNeeded] 한 곳에서 한다.
  static void noteTap() => _tapNotedAt = DateTime.now();

  static bool _takeTap() {
    final at = _tapNotedAt;
    _tapNotedAt = null;
    return at != null && DateTime.now().difference(at) < const Duration(minutes: 2);
  }

  /// 앱을 보고 있는 동안 온 알림을 누른 경우 — 앱 복귀 이벤트가 없으므로 알림 처리 쪽에서 직접 부른다.
  /// 복귀 이벤트가 먼저 표시([noteTap])를 꺼내 갔으면 아무것도 하지 않는다.
  static Future<void> confirmAfterTap() async {
    if (_tapNotedAt == null || !Get.isRegistered<SelfCareService>()) return;
    await Get.find<SelfCareService>().confirmIfNeeded();
  }

  Timer? _retryTimer;
  bool _confirming = false;

  /// 보내는 중에 알림을 눌러 다시 들어오면 새로 보내지 않고, 진행 중인 결과를 알려 주기만 한다.
  bool _announceNext = false;

  /// 앱이 열렸을 때 부른다. 앱을 열 때마다 서버를 부르지 않고, 오늘 아직 확인하지 않았거나
  /// 소식이 끊긴 날을 세는 중이거나 알림을 눌러 들어왔을 때만 보낸다.
  Future<void> confirmIfNeeded() async {
    final tapped = _takeTap();
    // 알림을 눌렀으면 조회를 기다리지 않고 바로 보낸다. 등록 여부를 아직 모를 때만 먼저 조회한다.
    if (!tapped || entity.value == null) await load();
    // 멈춘 동안(본인이 멈춤·만료)은 앱을 열어도 풀리지 않는다.
    if (!isActive) return;
    final doneToday = await _localDs.getConfirmedDate() == formatYmd(DateTime.now());
    final counting = (entity.value?.missedDays ?? 0) > 0;
    if (!tapped && doneToday && !counting) return;
    await confirm(fromTap: tapped);
  }

  /// [fromTap]이면 결과를 알려 준다. 앱을 그냥 열었을 때의 실패는 조용히 다시 시도한다.
  /// ⚠️ 서버가 받기 전에는 확인됨으로 보여 주지 않는다.
  Future<bool> confirm({required bool fromTap}) async {
    if (_confirming) {
      _announceNext = _announceNext || fromTap;
      return false;
    }
    _confirming = true;
    _announceNext = fromTap;
    try {
      final before = entity.value;
      final result = await _confirmUseCase();
      // 알림을 눌렀다가 늦게 전달된 경우에도 전달됐다고 알려 준다.
      final announce = _announceNext || confirmFailed.value || result.missedDays > 0;
      _retryTimer?.cancel();
      confirmFailed.value = false;
      await _localDs.saveConfirmedDate(formatYmd(DateTime.now()));
      if (before != null) entity.value = before.confirmedAt(DateTime.now());
      unawaited(load());
      if (result.contactSentAt != null) {
        unawaited(_showContacted(result, before?.contactAfterDays));
      } else if (announce) {
        unawaited(_notify(result.message ?? 'self_care_confirm_default'.tr));
      }
      return true;
    } on SelfCareException catch (e) {
      if (e.error == SelfCareError.network || e.error == SelfCareError.failed) _onConfirmFailed(_announceNext);
      return false;
    } catch (_) {
      _onConfirmFailed(_announceNext);
      return false;
    } finally {
      _confirming = false;
    }
  }

  void _onConfirmFailed(bool fromTap) {
    if (!isActive) return; // 보내는 사이에 그만뒀다
    if (fromTap) {
      confirmFailed.value = true;
      unawaited(_showFailed());
    }
    // 앱이 열려 있는 동안 인터넷이 돌아오면 저절로 전달되게 다시 시도한다. 연결 상태를 미리 묻지 않고
    // 실제로 보내 보는 방식이다(연결 조회는 절전 중 틀린 답을 준 적이 있다).
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (!isActive) {
        timer.cancel();
      } else if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(confirm(fromTap: false));
      }
    });
  }

  /// 화면(스플래시 이후)이 준비될 때까지 잠깐 기다린다.
  static Future<bool> _waitForUi() async {
    for (var i = 0; i < 50; i++) {
      if (Get.context != null && Get.currentRoute != AppRoutes.splash) return true;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    return false;
  }

  Future<void> _notify(String text) async {
    if (!await _waitForUi()) return;
    AppSnackbar.message(text, type: SnackType.info, scrim: false, position: SnackPosition.TOP);
  }

  Future<void> _showFailed() async {
    if (!await _waitForUi()) return;
    AppSnackbar.action(
      title: 'self_care_confirm_failed_title'.tr,
      text: 'self_care_confirm_failed_body'.tr,
      actionLabel: 'self_care_retry'.tr,
      onAction: () => unawaited(confirm(fromTap: true)),
    );
  }

  /// 이미 연락이 나간 뒤 앱을 열었을 때 — 무엇이 언제 나갔는지 숨기지 않고 알린다.
  Future<void> _showContacted(SelfCareConfirmResult result, int? days) async {
    if (!await _waitForUi()) return;
    final body = AppTextTheme.bodyMedium(color: GlassColors.body);
    await AppDialog.show<void>(
      GlassAlertDialog(
        icon: Icons.mark_email_read_rounded,
        title: Text('self_care_contacted_title'.tr),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'self_care_contacted_body'.trParams({
                'days': '${days ?? result.missedDays}',
                'date': LocalDateText.monthDayTime(result.contactSentAt!),
              }),
              style: body,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: PaperStyle.box(line: const Color(0xFF2CA58D), width: 1, radius: 14),
              child: MarkedText('self_care_contacted_safe', style: body),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Get.back<void>(), child: Text('common_confirm'.tr)),
        ],
      ),
    );
  }

  // ── 저장된 메시지 보내기 ──

  bool _sending = false;

  /// 저장된 글을 보여 주고(그 자리에서 고칠 수 있다) 연락받을 분께 보낸다(홈의 내 카드·안전 코드 화면 공통).
  ///
  /// 고쳐 보냈으면 저장할지 따로 묻는다 — 지금 상황에 맞춘 글이 소식이 끊겼을 때 나가면 안 된다.
  Future<void> askAndSendMessage() async {
    if (_sending) return;
    // 모두 받지 않겠다고 했으면 보낼 수 없다 — 이유와 고치는 칸이 있는 수정 화면으로 보낸다.
    if (entity.value?.isContactBlocked ?? false) {
      await AppNav.toNamed<void>(AppRoutes.selfCareEdit);
      return;
    }
    _sending = true;
    try {
      // 글은 휴대폰에 남기지 않으므로(아래 캐시 설명) 앱을 켠 직후에는 비어 있을 수 있다
      if ((entity.value?.message ?? '').isEmpty) await load();
      final saved = entity.value?.message ?? '';
      final sent = await SelfCareSendDialog.show(message: saved, onSend: (text) => _send(text, saved: saved));
      if (sent == null) return;
      if (sent == saved.trim()) {
        AppSnackbar.message('self_care_send_done'.tr, type: SnackType.info);
        return;
      }
      final keep = await AppSnackbar.confirm(
        'self_care_send_done_save'.tr,
        confirmLabel: 'common_save'.tr,
        cancelLabel: 'self_care_send_not_save'.tr,
      );
      if (keep) await _saveMessage(sent);
    } finally {
      _sending = false;
    }
  }

  Future<bool> _send(String text, {required String saved}) async {
    try {
      await _sendMessageUseCase(message: text == saved.trim() ? null : text);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 고쳐 보낸 글을 앞으로 쓸 글로 저장한다 — 나머지 값은 서버의 최신 값 그대로 둔다.
  Future<void> _saveMessage(String text) async {
    try {
      final e = await _getUseCase();
      if (!e.isRegistered || e.isSolo) throw const SelfCareException(SelfCareError.failed);
      await apply(await _saveUseCase(SelfCareInput(
        contactAfterDays: e.contactAfterDays ?? SelfCareEntity.minDays,
        myEmail: e.myEmail,
        contacts: e.contacts,
        nickname: e.nickname,
        message: text,
        includeLocation: e.includeLocation,
      )));
      AppSnackbar.message('self_care_saved'.tr, type: SnackType.info);
    } catch (_) {
      AppSnackbar.message('self_care_save_failed'.tr, type: SnackType.error);
    }
  }

  // ── 인증번호를 받으러 간 사이 앱이 정리됐을 때 ──

  /// 앱이 새로 켜져 대시보드가 처음 뜰 때 — 등록 중 이메일 인증번호를 보내 두고(10분 안) 인증을 마치지 못했으면
  /// 등록 화면의 번호 칸으로 바로 데려간다. 메일 앱(네이버 등)에 다녀오는 사이 메모리가 모자라 안드로이드가 앱을
  /// 정리하면 처음부터 다시 켜진다(2026-12-18 갤럭시 A32 실측). 알림을 눌러 다른 화면으로 가는 중이면 데려가지 않는다.
  Future<void> resumeEmailCodeIfPending() async {
    final draft = await _draftUseCase.load();
    if (!draft.hasLiveCode) return;
    // 스플래시가 대시보드로 넘어간 뒤에 연다(첫 화면 전환과 겹치지 않게)
    for (var i = 0; i < 10 && Get.currentRoute != AppRoutes.guardianDashboard; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    if (Get.currentRoute != AppRoutes.guardianDashboard) return;
    AppNav.toNamed<void>(AppRoutes.selfCareSetup, arguments: {'resume_code': true});
  }

  // ── 구독이 필요할 때 등록 화면으로 돌아오기 ──

  Worker? _subscriptionWorker;

  /// 구독 화면(설정)으로 보낸 뒤, 구독이 켜지면 등록 4단계로 되돌아온다. 쓰던 내용은 휴대폰에 남아 있다.
  void returnToSetupAfterSubscribe() {
    _subscriptionWorker?.dispose();
    _subscriptionWorker = ever<bool>(Get.find<SubscriptionService>().isActive, (active) {
      if (!active) return;
      _subscriptionWorker?.dispose();
      _subscriptionWorker = null;
      // 연락받을 분 없이 쓰던 사람은 등록한 상태에서도 연락받을 분을 추가하러 돌아온다.
      if (isRegistered && !(entity.value?.isSolo ?? false)) return;
      AppNav.toNamed<void>(AppRoutes.selfCareSetup, arguments: {'resume': true});
    });
  }

  // ── 휴대폰에 남기는 값(화면을 바로 그리기 위한 것) ──
  // 이메일 주소·전화번호와 전할 글은 남기지 않는다(연락받을 분은 방법과 상태만) — 카드를 그리는 데 필요 없고 수정 화면은 서버에서 새로 받는다.

  static Map<String, dynamic> _toCache(SelfCareEntity e, SelfCareOptions options) => {
        'status': e.status.name,
        'stop_reason': e.stopReason?.name,
        'contact_after_days': e.contactAfterDays,
        'missed_days': e.missedDays,
        'nickname': e.nickname,
        'contacts': [
          for (final c in e.contacts) {'method': c.method.name, 'status': c.status?.name},
        ],
        'options': SelfCareOptionsModel.fromEntity(options).toJson(),
        'level': e.level,
        'last_seen': e.lastSeen?.toIso8601String(),
        'battery_level': e.batteryLevel,
        'weekly_steps': e.weeklySteps,
        'heartbeat_hour': e.heartbeatHour,
        'heartbeat_minute': e.heartbeatMinute,
      };

  static SelfCareEntity? _fromCache(Map<String, dynamic>? c) {
    if (c == null) return null;
    DateTime? time(String key) => DateTime.tryParse(c[key] as String? ?? '');
    return SelfCareEntity(
      status: SelfCareStatus.values.asNameMap()[c['status']] ?? SelfCareStatus.none,
      stopReason: SelfCareStopReason.values.asNameMap()[c['stop_reason']],
      contactAfterDays: c['contact_after_days'] as int?,
      missedDays: c['missed_days'] as int?,
      nickname: c['nickname'] as String? ?? '',
      contacts: [
        for (final contact in c['contacts'] as List? ?? const [])
          ?SelfCareContactModel.fromJson(Map<String, dynamic>.from(contact as Map)).toEntity(),
      ],
      options: c['options'] == null
          ? null
          : SelfCareOptionsModel.fromJson(Map<String, dynamic>.from(c['options'] as Map)).toEntity(),
      level: c['level'] as String? ?? 'normal',
      lastSeen: time('last_seen'),
      batteryLevel: c['battery_level'] as int?,
      weeklySteps: ((c['weekly_steps'] as List?) ?? const []).map((e) => (e as num?)?.toInt()).toList(),
      heartbeatHour: c['heartbeat_hour'] as int? ?? 18,
      heartbeatMinute: c['heartbeat_minute'] as int? ?? 0,
    );
  }
}
