import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/services/guardian_subject_service.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/utils/constants.dart';
import 'package:anbucheck/app/core/widgets/self_care_preview_dialog.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_contact_form.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// "나를 위한 안부" 등록 — 움직이는 소개(-1) → 소개(0) → 연락할 때(1) → 연락처(2) → 전할 글(3) → 확인(4) → 완료(5)
///
/// 1단계에서 [다른 사람에게 연락하지 않기]를 누르면 2·3을 건너뛰고 확인(4)으로 간다([solo]).
/// 그렇게 쓰던 사람이 수정 화면에서 연락받을 분을 추가하면 1단계부터 다시 연다([adding]).
///
/// 쓰던 내용은 휴대폰에만 남기고, 4단계를 마쳐야 서버에 저장한다.
class SelfCareSetupController extends BaseController {
  SelfCareSetupController({
    required SaveSelfCareUseCase save,
    required SelfCareDraftUseCase draft,
    required PreviewSelfCareUseCase preview,
    required SendEmailCodeUseCase sendCode,
    required ConfirmEmailCodeUseCase confirmCode,
    required CheckEmailDomainUseCase checkEmail,
  })  : _save = save,
        _draft = draft,
        _preview = preview,
        _checkEmail = checkEmail {
    emailForm = SelfCareEmailForm(sendCode, confirmCode, onChanged: _scheduleDraftSave);
    messageForm = SelfCareMessageForm(onChanged: _scheduleDraftSave);
  }

  final SaveSelfCareUseCase _save;
  final SelfCareDraftUseCase _draft;
  final PreviewSelfCareUseCase _preview;
  final CheckEmailDomainUseCase _checkEmail;
  final _service = Get.find<SelfCareService>();
  final _subscription = Get.find<SubscriptionService>();

  static const showStep = -1;
  static const introStep = 0;
  static const confirmStep = 4;
  static const doneStep = 5;

  final step = showStep.obs;

  /// 소개를 끝까지 봤는가 — 한 번 켜지면 다시 올려도 꺼지지 않는다
  final introRead = false.obs;

  final daysForm = SelfCareDaysForm();
  late final SelfCareEmailForm emailForm;
  late final SelfCareMessageForm messageForm;
  late final contactsForm = SelfCareContactsForm(onChanged: _scheduleDraftSave, checkEmail: _checkEmail.call);

  /// 다른 사람에게 연락하지 않고 시작하는 중
  final solo = false.obs;

  /// 이미 쓰고 있는 사람이 연락받을 분을 추가하러 들어왔는가
  late final bool adding;

  final agreed = false.obs;
  final submitting = false.obs;
  final previewing = false.obs;

  bool get needsSubscription => !_subscription.isActive.value;

  bool get canGoNext => switch (step.value) {
        showStep => true,
        introStep => introRead.value,
        1 => daysForm.isValid,
        2 => emailForm.isVerified && contactsForm.isValid && !contactsForm.hasEmail(emailForm.email.value),
        3 => messageForm.isValid,
        // 연락받을 분이 없으면 저장할 개인정보도 없어 동의를 묻지 않는다
        _ => (agreed.value || solo.value) && !submitting.value,
      };

  Timer? _draftTimer;
  /// 임시 저장한 값을 다 읽기 전에는 저장하지 않는다(빈 값으로 덮어쓰지 않게)
  bool _loaded = false;
  bool _finished = false;
  Worker? _daysWorker;

  @override
  void onInit() {
    super.onInit();
    final args = AppNav.arguments;
    final resume = args is Map && args['resume'] == true;
    adding = _service.isRegistered;
    if (adding) {
      introRead.value = true;
      step.value = 1;
    }
    _loadDraft(resumeToConfirm: resume);
  }

  Future<void> _loadDraft({required bool resumeToConfirm}) async {
    final draft = await _draft.load();
    if (isClosed) return;
    daysForm.set(draft.days);
    emailForm.fill(draft.myEmail, verified: draft.verifiedEmail, verifiedToken: draft.emailToken);
    contactsForm.fill(draft.contacts);
    messageForm.fill(nicknameText: draft.nickname, messageText: draft.message);
    _loaded = true;
    _daysWorker = ever(daysForm.days, (_) => _scheduleDraftSave());
    if (resumeToConfirm) {
      introRead.value = true;
      solo.value = draft.solo && !adding;
      step.value = solo.value ? confirmStep : _firstIncompleteStep();
    }
  }

  int _firstIncompleteStep() {
    for (var s = 1; s < confirmStep; s++) {
      step.value = s;
      if (!canGoNext) return s;
    }
    return confirmStep;
  }

  void _scheduleDraftSave() {
    if (_finished) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 500), _saveDraft);
  }

  Future<void> _saveDraft() async {
    _draftTimer?.cancel();
    if (_finished || !_loaded) return;
    await _draft.save(SelfCareDraft(
      days: daysForm.days.value ?? 5,
      myEmail: emailForm.email.value,
      verifiedEmail: emailForm.verifiedEmail.value,
      emailToken: emailForm.token,
      contacts: contactsForm.contacts.toList(),
      nickname: messageForm.nickname.value,
      message: messageForm.message.value,
      solo: solo.value,
    ));
  }

  SelfCareInput get _input => solo.value
      ? const SelfCareInput.solo()
      : SelfCareInput(
        contactAfterDays: daysForm.days.value ?? 5,
        myEmail: emailForm.email.value,
        emailToken: emailForm.token,
        contacts: contactsForm.contacts.toList(),
        nickname: messageForm.nickname.value.trim(),
        message: messageForm.message.value.trim(),
      );

  void next() {
    if (!canGoNext) return;
    if (step.value == confirmStep) {
      submit();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    solo.value = false;
    _saveDraft();
    step.value++;
  }

  /// [다른 사람에게 연락하지 않기] — 이메일과 전할 글을 건너뛰고 확인 화면으로 간다.
  void skipContacts() {
    FocusManager.instance.primaryFocus?.unfocus();
    solo.value = true;
    _saveDraft();
    step.value = confirmStep;
  }

  /// 뒤로 — 앞 단계로, 움직이는 소개에서는 화면을 닫는다. 완료 화면에서는 [확인]과 같다(등록 화면으로 돌아가지 않는다).
  void back() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (submitting.value) return;
    switch (step.value) {
      case showStep:
        AppNav.back<void>();
      case doneStep:
        finish();
      case 1 when adding:
        AppNav.back<void>();
      case confirmStep when solo.value:
        step.value = 1;
      default:
        step.value--;
    }
  }

  /// 제목 줄의 X — 어느 단계에서든 바로 닫는다. 쓰던 내용은 닫힐 때 저장돼 다음에 이어서 쓴다([onClose]).
  void leave() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (submitting.value) return;
    AppNav.back<void>();
  }

  Future<void> openPrivacyPolicy() =>
      launchUrl(Uri.parse(AppConstants.privacyPolicyUrl), mode: LaunchMode.externalApplication);

  Future<void> openPreview() async {
    if (previewing.value) return;
    previewing.value = true;
    try {
      final preview = await _preview(_input);
      await SelfCarePreviewDialog.show(preview);
    } catch (_) {
      AppSnackbar.message('self_care_preview_failed'.tr, type: SnackType.error);
    } finally {
      previewing.value = false;
    }
  }

  Future<void> submit() async {
    if (submitting.value) return;
    if (needsSubscription) {
      _goToSubscribe();
      return;
    }
    submitting.value = true;
    try {
      // 안부가 오려면 이 휴대폰이 내 안부를 보내는 기능(내 안전 코드)이 켜져 있어야 한다.
      final ready = await Get.find<GuardianDashboardController>().ensureSubjectFeature();
      if (!ready) {
        AppSnackbar.message('self_care_start_failed'.tr, type: SnackType.error);
        return;
      }
      final saved = await _save(_input);
      _finished = true;
      _draftTimer?.cancel();
      await _draft.clear();
      await _service.apply(saved);
      step.value = doneStep;
    } on SelfCareException catch (e) {
      switch (e.error) {
        case SelfCareError.subscriptionRequired:
          _goToSubscribe();
        case SelfCareError.codeExpired:
          emailForm.expire();
          step.value = 2;
        case SelfCareError.limit:
          AppSnackbar.message(
            'add_subject_error_limit'.trParams({'max': '${Get.find<GuardianSubjectService>().maxSubjects.value}'}),
            type: SnackType.error,
          );
        default:
          AppSnackbar.message('self_care_start_failed'.tr, type: SnackType.error);
      }
    } catch (_) {
      AppSnackbar.message('self_care_start_failed'.tr, type: SnackType.error);
    } finally {
      submitting.value = false;
    }
  }

  /// 무료 체험이나 구독이 끝난 사람 — 구독 화면(설정)으로 보내고, 구독이 켜지면 이 단계로 돌아온다.
  Future<void> _goToSubscribe() async {
    await _saveDraft();
    _service.returnToSetupAfterSubscribe();
    AppNav.offNamed<void>(AppRoutes.guardianSettings);
  }

  /// 완료 화면의 [확인] — 연결 화면에서 새로 생긴 내 카드를 보여 준다.
  void finish() => AppNav.offToConnection();

  @override
  void onClose() {
    _draftTimer?.cancel();
    if (!_finished) unawaited(_saveDraft());
    _daysWorker?.dispose();
    daysForm.dispose();
    emailForm.dispose();
    messageForm.dispose();
    super.onClose();
  }
}
