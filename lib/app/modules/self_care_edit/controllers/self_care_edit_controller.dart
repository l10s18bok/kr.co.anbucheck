import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/self_care_preview_dialog.dart';
import 'package:anbucheck/app/core/widgets/self_care_stop_dialog.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_contact_form.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 수정 화면 안의 칸 — [바꾸기]를 누르면 같은 라우트 안에서 그 칸만 크게 연다
enum SelfCareEditSection { main, days, myEmail, contacts }

/// "나를 위한 안부 수정"
class SelfCareEditController extends BaseController {
  SelfCareEditController({
    required GetSelfCareUseCase load,
    required SaveSelfCareUseCase save,
    required PreviewSelfCareUseCase preview,
    required SendTestEmailUseCase testEmail,
    required PauseSelfCareUseCase pause,
    required ResumeSelfCareUseCase resume,
    required StopSelfCareUseCase stop,
    required SendEmailCodeUseCase sendCode,
    required ConfirmEmailCodeUseCase confirmCode,
    required CheckEmailDomainUseCase checkEmail,
  })  : _load = load,
        _save = save,
        _preview = preview,
        _testEmail = testEmail,
        _pause = pause,
        _resume = resume,
        _stop = stop {
    emailForm = SelfCareEmailForm(sendCode, confirmCode);
    contactsForm = SelfCareContactsForm(checkEmail: checkEmail.call);
  }

  final GetSelfCareUseCase _load;
  final SaveSelfCareUseCase _save;
  final PreviewSelfCareUseCase _preview;
  final SendTestEmailUseCase _testEmail;
  final PauseSelfCareUseCase _pause;
  final ResumeSelfCareUseCase _resume;
  final StopSelfCareUseCase _stop;
  final _service = Get.find<SelfCareService>();

  /// 서버에 저장된 값(바뀐 것이 있는지 비교하는 기준). null이면 아직 받지 못함.
  final saved = Rxn<SelfCareEntity>();
  final loadFailed = false.obs;
  final section = SelfCareEditSection.main.obs;
  final saving = false.obs;
  final busy = false.obs;

  // 저장 전까지 들고 있는 값
  final days = 5.obs;
  final myEmail = ''.obs;
  String? _emailToken;
  final contacts = <SelfCareContact>[].obs;
  final includeLocation = true.obs;
  final messageForm = SelfCareMessageForm();

  // 칸을 열었을 때 쓰는 입력 상태
  final daysForm = SelfCareDaysForm();
  late final SelfCareEmailForm emailForm;
  late final SelfCareContactsForm contactsForm;

  RxBool get notificationsOff => _service.notificationsOff;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  @override
  void onResumed() {
    super.onResumed();
    // 설정에서 알림을 켜고 돌아온 경우 안내를 바로 걷는다
    _service.load();
  }

  Future<void> load() async {
    loadFailed.value = false;
    try {
      final entity = await _load();
      if (isClosed) return;
      _fill(entity);
      await _service.apply(entity);
    } catch (_) {
      if (!isClosed) loadFailed.value = true;
    }
  }

  void _fill(SelfCareEntity entity) {
    saved.value = entity;
    days.value = entity.contactAfterDays ?? 5;
    myEmail.value = entity.myEmail;
    _emailToken = null;
    contacts.assignAll(entity.contacts);
    includeLocation.value = entity.includeLocation;
    messageForm.fill(nicknameText: entity.nickname, messageText: entity.message);
  }

  bool get isDirty {
    final s = saved.value;
    if (s == null || s.isSolo) return false;
    return days.value != s.contactAfterDays ||
        myEmail.value != s.myEmail ||
        !SelfCareContactsForm.isSame(contacts, s.contacts) ||
        includeLocation.value != s.includeLocation ||
        messageForm.nickname.value.trim() != s.nickname ||
        messageForm.message.value.trim() != s.message;
  }

  bool get canSave => isDirty && messageForm.isValid && !saving.value;

  SelfCareInput get _input => SelfCareInput(
        contactAfterDays: days.value,
        myEmail: myEmail.value,
        emailToken: _emailToken,
        contacts: contacts.toList(),
        nickname: messageForm.nickname.value.trim(),
        message: messageForm.message.value.trim(),
        includeLocation: includeLocation.value,
      );

  // ── 칸 열고 닫기 ──

  void open(SelfCareEditSection value) {
    FocusManager.instance.primaryFocus?.unfocus();
    switch (value) {
      case SelfCareEditSection.days:
        daysForm.set(days.value);
      case SelfCareEditSection.myEmail:
        emailForm.onEmailChanged('');
        emailForm.fill(myEmail.value, verified: myEmail.value, verifiedToken: _emailToken);
      case SelfCareEditSection.contacts:
        contactsForm.fill(contacts);
      case SelfCareEditSection.main:
        break;
    }
    section.value = value;
  }

  /// 새로 쓴 내 이메일이 연락받을 분 목록에 이미 있는가
  bool get isMyEmailInContacts => contacts.any((c) => SelfCareContactsForm.isMine(c, emailForm.email.value));

  bool get canApplySection => switch (section.value) {
        SelfCareEditSection.days => daysForm.isValid,
        SelfCareEditSection.myEmail => emailForm.isVerified && !isMyEmailInContacts,
        SelfCareEditSection.contacts => contactsForm.isValid && !contactsForm.hasEmail(myEmail.value),
        SelfCareEditSection.main => false,
      };

  /// 칸에서 [확인] — 값만 옮기고, 서버에는 [저장]을 눌러야 간다
  void applySection() {
    if (!canApplySection) return;
    switch (section.value) {
      case SelfCareEditSection.days:
        days.value = daysForm.days.value!;
      case SelfCareEditSection.myEmail:
        myEmail.value = emailForm.email.value;
        _emailToken = emailForm.token;
      case SelfCareEditSection.contacts:
        contacts.assignAll(contactsForm.contacts);
      case SelfCareEditSection.main:
        break;
    }
    _closeSection();
  }

  void _closeSection() {
    FocusManager.instance.primaryFocus?.unfocus();
    section.value = SelfCareEditSection.main;
  }

  void back() {
    if (section.value != SelfCareEditSection.main) {
      _closeSection();
    } else {
      AppNav.back<void>();
    }
  }

  // ── 동작 ──

  Future<void> save() async {
    if (!canSave) return;
    FocusManager.instance.primaryFocus?.unfocus();
    saving.value = true;
    try {
      final entity = await _save(_input);
      _fill(entity);
      await _service.apply(entity);
      AppSnackbar.message('self_care_saved'.tr, type: SnackType.info);
    } on SelfCareException catch (e) {
      if (e.error == SelfCareError.subscriptionRequired) {
        // 만료 중에는 고칠 수 없다 — 구독은 설정 화면에서 한다
        AppNav.toNamed<void>(AppRoutes.guardianSettings);
      } else if (e.error == SelfCareError.codeExpired) {
        open(SelfCareEditSection.myEmail);
        emailForm.expire();
      } else {
        AppSnackbar.message('self_care_save_failed'.tr, type: SnackType.error);
      }
    } catch (_) {
      AppSnackbar.message('self_care_save_failed'.tr, type: SnackType.error);
    } finally {
      saving.value = false;
    }
  }

  /// 연락받을 분 없이 쓰던 사람의 [추가] — 이메일과 전할 글도 필요하므로 등록 화면을 1단계부터 연다.
  Future<void> addContacts() async {
    await AppNav.toNamed<void>(AppRoutes.selfCareSetup);
  }

  /// [다른 사람에게 연락하지 않기] — 저장한 연락처와 글이 지워지므로 한 번 더 묻고 바로 저장한다.
  Future<void> askSolo() async {
    final ok = await AppDialog.show<bool>(
      GlassAlertDialog(
        icon: Icons.person_off_outlined,
        title: Text('self_care_solo_title'.tr),
        content: Text('self_care_solo_body'.tr),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: Text('common_cancel'.tr)),
          TextButton(onPressed: () => Get.back(result: true), child: Text('self_care_solo_confirm'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      final entity = await _save(const SelfCareInput.solo());
      _fill(entity);
      _closeSection();
      await _service.apply(entity);
      AppSnackbar.message('self_care_saved'.tr, type: SnackType.info);
    }, 'self_care_save_failed');
  }

  Future<void> _run(Future<void> Function() action, String failedKey) async {
    if (busy.value) return;
    busy.value = true;
    try {
      await action();
    } catch (_) {
      AppSnackbar.message(failedKey.tr, type: SnackType.error);
    } finally {
      busy.value = false;
    }
  }

  Future<void> openPreview() =>
      _run(() async => SelfCarePreviewDialog.show(await _preview(_input)), 'self_care_preview_failed');

  Future<void> sendTestEmail() => _run(() async {
        await _testEmail();
        AppSnackbar.message('self_care_test_sent'.tr, type: SnackType.info);
      }, 'self_care_test_failed');

  /// 잠시 멈추기 — 기간은 정하지 않는다. [다시 시작하기]를 누를 때까지 멈춘다.
  Future<void> askPause() async {
    final ok = await AppDialog.show<bool>(
      GlassAlertDialog(
        icon: Icons.pause_rounded,
        title: Text('self_care_pause_title'.tr),
        content: Text('self_care_pause_body'.tr),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: Text('common_cancel'.tr)),
          TextButton(onPressed: () => Get.back(result: true), child: Text('self_care_pause_row'.tr)),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await _pause();
      await _refreshStatus();
    }, 'self_care_save_failed');
  }

  Future<void> resumeNow() => _run(() async {
        await _resume();
        await _refreshStatus();
      }, 'self_care_save_failed');

  /// 그만두기 — 끝나면 고칠 것이 없으므로 화면을 닫는다
  Future<void> askStop() async {
    if (busy.value || !await SelfCareStopDialog.ask(solo: saved.value?.isSolo ?? false)) return;
    await _run(() async {
      await _stop();
      await _service.apply(SelfCareEntity.empty);
      AppNav.back<void>();
    }, 'self_care_stop_failed');
  }

  /// 상태만 새로 받는다 — 쓰던 글은 그대로 둔다
  Future<void> _refreshStatus() async {
    final entity = await _load();
    saved.value = entity;
    await _service.apply(entity);
  }

  Future<void> openNotificationSettings() => openAppSettings();

  void openLastLocation() {
    final location = saved.value?.lastLocation;
    if (location == null) return;
    AppNav.toNamed<void>(AppRoutes.guardianEmergencyMap, arguments: {
      'lat': location.lat,
      'lng': location.lng,
      'accuracy': location.accuracy,
      'capturedAt': location.capturedAt,
      'subjectNickname': _service.displayName,
      'isSaved': true,
    });
  }

  @override
  void onClose() {
    messageForm.dispose();
    daysForm.dispose();
    emailForm.dispose();
    super.onClose();
  }
}
