import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/confetti_burst.dart';
import 'package:anbucheck/app/core/widgets/marked_text.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_setup_controller.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_form_views.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show.dart';

/// "나를 위한 안부" 등록 화면 — 한 라우트 안에서 단계만 바꾼다(뒤로 가기가 앞 단계로 간다).
class SelfCareSetupPage extends GetView<SelfCareSetupController> {
  const SelfCareSetupPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final step = controller.step.value;
      return PopScope(
        // 시스템 뒤로 가기도 언제나 controller.back()을 거친다 — 화면을 닫는 길에서 쓰던 내용을 지울지 묻는다(_exit).
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.back();
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: KeyedSubtree(
            key: ValueKey(step),
            child: switch (step) {
              SelfCareSetupController.showStep => SelfCareShow(
                  onBack: controller.back,
                  onLeave: controller.leave,
                  onNext: controller.next,
                ),
              SelfCareSetupController.introStep => _Intro(controller),
              1 => _Days(controller),
              2 => _Contacts(controller),
              3 => _Message(controller),
              SelfCareSetupController.confirmStep =>
                controller.solo.value ? _SoloConfirm(controller) : _Confirm(controller),
              _ => _Done(controller),
            },
          ),
        ),
      );
    });
  }
}

/// 단계 화면의 아래 버튼
class _NextButton extends StatelessWidget {
  const _NextButton(this.controller, {required this.step, this.label});

  final SelfCareSetupController controller;
  final int step;
  final String? label;

  @override
  Widget build(BuildContext context) => Obx(() => SelfCareStepButton(
        label: label ?? 'common_next'.tr,
        // 소개는 1단계와 같은 색
        step: step < 1 ? 1 : step,
        enabled: controller.canGoNext || controller.submitting.value,
        busy: controller.submitting.value,
        onPressed: controller.next,
      ));
}

class _Intro extends StatelessWidget {
  const _Intro(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) {
    final body = AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5);
    final bold = TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700);
    final teal = TextStyle(color: SelfCareColors.teal, fontWeight: FontWeight.w700);
    const rows = [
      ('self_care_intro_daily', 'self_care_intro_daily_body', null),
      ('self_care_intro_before', 'self_care_intro_before_body', 'self_care_intro_before_note'),
      ('self_care_intro_day', 'self_care_intro_day_body', null),
    ];
    Widget line(Widget child, {bool last = false}) => Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: 10.h),
          decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: SelfCareColors.divider))),
          child: child,
        );
    return SelfCareScaffold(
      title: 'self_care_title'.tr,
      onBack: controller.back,
      onLeave: controller.leave,
      requireScrollToEnd: () => controller.introRead.value = true,
      footer: _NextButton(controller, step: 0),
      children: [
        MarkedText(
          'self_care_intro_headline',
          style: AppTextTheme.headlineMedium(fw: FontWeight.w700).copyWith(fontSize: 21.sp, height: 1.34),
          boldStyle: TextStyle(color: SelfCareColors.orange, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 14.h),
        SelfCareBox(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
          child: Column(
            children: [
              line(MarkedText('self_care_intro_usual', style: body, boldStyle: teal)),
              for (var i = 0; i < rows.length; i++)
                line(
                  last: i == rows.length - 1,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 제목은 설명 위에 — 옆에 두면 칸이 좁아 낱말 중간에서 끊긴다.
                      Text(
                        rows[i].$1.tr,
                        style: AppTextTheme.bodyMedium(color: GuardianPalette.accent, fw: FontWeight.w700)
                            .copyWith(height: 1.5),
                      ),
                      MarkedText(rows[i].$2, style: body, boldStyle: bold),
                      if (rows[i].$3 != null) ...[
                        SizedBox(height: 3.h),
                        SelfCareNote(rows[i].$3!.tr),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 14.h),
        MarkedText('self_care_intro_example', style: body, boldStyle: bold),
        SizedBox(height: 14.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: SelfCareColors.teal.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: SelfCareColors.teal, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('self_care_intro_ok_when'.tr, style: body),
              MarkedText(
                'self_care_intro_ok',
                style: AppTextTheme.bodyLarge(color: AppColors.textPrimary, fw: FontWeight.w700).copyWith(height: 1.45),
                boldStyle: TextStyle(color: SelfCareColors.teal, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Days extends StatelessWidget {
  const _Days(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) => SelfCareScaffold(
        title: 'self_care_when'.tr,
        onBack: controller.back,
        onLeave: controller.leave,
        progress: 1,
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _NextButton(controller, step: 1),
            if (!controller.adding) SelfCareSkipButton(onPressed: controller.skipContacts),
          ],
        ),
        children: [
          SelfCareHeadline('self_care_days_headline'.tr),
          SizedBox(height: 16.h),
          SelfCareDaysFields(form: controller.daysForm),
          SizedBox(height: 12.h),
          SelfCareBox(
            line: SelfCareColors.orange,
            child: Text(
              'self_care_not_emergency'.tr,
              style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5),
            ),
          ),
        ],
      );
}

class _Contacts extends StatelessWidget {
  const _Contacts(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) => SelfCareScaffold(
        title: 'self_care_contacts_title'.tr,
        onBack: controller.back,
        onLeave: controller.leave,
        progress: 2,
        footer: _NextButton(controller, step: 2),
        children: [
          SelfCareHeadline('self_care_contacts_headline'.tr),
          SizedBox(height: 18.h),
          SelfCareEmailFields(form: controller.emailForm),
          Padding(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            child: ColoredBox(color: SelfCareColors.divider, child: const SizedBox(height: 1)),
          ),
          SelfCareContactsFields(form: controller.contactsForm, myEmail: () => controller.emailForm.email.value),
        ],
      );
}

class _Message extends StatelessWidget {
  const _Message(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) {
    final form = controller.messageForm;
    final accent = GuardianPalette.accent;
    return SelfCareScaffold(
      title: 'self_care_message'.tr,
      onBack: controller.back,
      onLeave: controller.leave,
      progress: 3,
      footer: _NextButton(controller, step: 3),
      children: [
        SelfCareHeadline('self_care_message_headline'.tr),
        SizedBox(height: 18.h),
        SelfCareNicknameField(form: form, label: 'self_care_nickname_label'.tr),
        SizedBox(height: 6.h),
        SelfCareNote('self_care_nickname_note'.tr),
        Obx(() {
          final name = form.nickname.value.trim();
          return AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: name.isEmpty
                ? const SizedBox(width: double.infinity)
                : Container(
                    width: double.infinity,
                    margin: EdgeInsets.only(top: 8.h),
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelfCareNote('self_care_subject_preview_label'.tr),
                        SizedBox(height: 2.h),
                        MarkedText(
                          'self_care_subject_preview',
                          params: {'name': name, 'days': '${controller.daysForm.days.value ?? 5}'},
                          style: AppTextTheme.bodyMedium(color: AppColors.textPrimary, fw: FontWeight.w700),
                          boldStyle: TextStyle(color: accent, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
          );
        }),
        SizedBox(height: 18.h),
        SelfCareMessageField(form: form),
        SizedBox(height: 14.h),
        SelfCareBox(
          line: accent,
          child: MarkedText(
            'self_care_message_tip',
            style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5),
            boldStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _Confirm extends StatelessWidget {
  const _Confirm(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) => SelfCareScaffold(
        title: 'self_care_confirm_title'.tr,
        onBack: controller.back,
        onLeave: controller.leave,
        progress: 4,
        footer: _NextButton(controller, step: 4, label: 'common_start'.tr),
        children: [
          SelfCareHeadline('self_care_confirm_headline'.tr),
          SizedBox(height: 16.h),
          SelfCareBox(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 2.h),
            child: Column(
              children: [
                SelfCareRow(label: 'self_care_my_email'.tr, trailing: controller.emailForm.email.value),
                SelfCareRow(
                  label: 'self_care_contact'.tr,
                  // 번호는 아랍어에서도 왼쪽부터 읽는다(U+200E)
                  trailing: controller.contactsForm.contacts.map((c) => '\u200E${c.value}').join('\n'),
                ),
                SelfCareRow(
                  label: 'self_care_when'.tr,
                  trailing: 'self_care_when_value'.trParams({'days': '${controller.daysForm.days.value ?? 5}'}),
                ),
                SelfCareRow(label: 'self_care_nickname'.tr, trailing: controller.messageForm.nickname.value.trim()),
                SelfCareRow(
                  label: 'self_care_mail_to_send'.tr,
                  trailing: 'self_care_preview'.tr,
                  chevron: true,
                  last: true,
                  onTap: controller.openPreview,
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          Obx(() => SelfCareCheckRow(
                checked: controller.agreed.value,
                boxed: false,
                onTap: controller.agreed.toggle,
                child: Text.rich(
                  TextSpan(
                    style: AppTextTheme.bodyMedium(color: AppColors.textPrimary).copyWith(height: 1.5),
                    children: [
                      TextSpan(text: '${'self_care_consent'.tr} '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: controller.openPrivacyPolicy,
                          child: Text(
                            'self_care_consent_more'.tr,
                            style: AppTextTheme.bodyMedium(color: GuardianPalette.accent, fw: FontWeight.w700).copyWith(
                              height: 1.5,
                              decoration: TextDecoration.underline,
                              decorationColor: GuardianPalette.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )),
          _SubscribeNotice(controller),
        ],
      );
}

/// 무료 체험·구독이 끝난 사람에게만 — [시작하기]를 누르면 구독 화면이 먼저 열린다
class _SubscribeNotice extends StatelessWidget {
  const _SubscribeNotice(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) => Obx(() => controller.needsSubscription
      ? Padding(
          padding: EdgeInsets.only(top: 14.h),
          child: SelfCareBox(
            line: GuardianPalette.accent,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('self_care_subscribe_title'.tr,
                    style: AppTextTheme.bodyMedium(color: AppColors.textPrimary, fw: FontWeight.w700)),
                SizedBox(height: 4.h),
                Text('self_care_subscribe_body'.tr,
                    style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5)),
              ],
            ),
          ),
        )
      : const SizedBox.shrink());
}

/// 연락받을 분 없이 시작할 때 — 아무에게도 알리지 않는다는 점을 시작하기 전에 분명히 알린다
class _SoloConfirm extends StatelessWidget {
  const _SoloConfirm(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) => SelfCareScaffold(
        title: 'self_care_confirm_title'.tr,
        onBack: controller.back,
        onLeave: controller.leave,
        progress: 4,
        footer: _NextButton(controller, step: 4, label: 'common_start'.tr),
        children: [
          SelfCareHeadline('self_care_confirm_headline'.tr),
          SizedBox(height: 16.h),
          SelfCareBox(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 2.h),
            child: Column(
              children: [
                SelfCareRow(label: 'self_care_ask_where'.tr, trailing: 'self_care_my_phone'.tr, shortValue: true),
                SelfCareRow(label: 'self_care_contact'.tr, trailing: 'self_care_none'.tr, shortValue: true, last: true),
              ],
            ),
          ),
          SizedBox(height: 14.h),
          SelfCareBox(
            line: SelfCareColors.orange,
            child: MarkedText(
              'self_care_solo_notice',
              style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5),
              boldStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
            ),
          ),
          SizedBox(height: 10.h),
          SelfCareNote('self_care_solo_later'.tr),
          _SubscribeNotice(controller),
        ],
      );
}

class _Done extends StatelessWidget {
  const _Done(this.controller);

  final SelfCareSetupController controller;

  @override
  Widget build(BuildContext context) {
    final entity = Get.find<SelfCareService>().entity.value;
    final body = AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.6, fontSize: 15.sp);
    final bold = TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800);
    return SelfCareScaffold(
      title: 'self_care_title'.tr,
      overlay: const ConfettiBurst(),
      footer: Padding(
        padding: EdgeInsets.only(top: 8.h, bottom: 6.h),
        child: SizedBox(
          width: double.infinity,
          child: SelfCareOutlineButton(
            label: 'common_confirm'.tr,
            height: 60.h,
            onPressed: controller.finish,
          ),
        ),
      ),
      children: [
        SizedBox(height: 36.h),
        Center(child: _PopCheck(color: SelfCareColors.teal)),
        SizedBox(height: 18.h),
        Text(
          'self_care_done_headline'.tr,
          textAlign: TextAlign.center,
          style: AppTextTheme.headlineLarge(fw: FontWeight.w800),
        ),
        SizedBox(height: 18.h),
        MarkedText(
          'self_care_done_time',
          params: {'time': formatTimeOfDay(entity?.heartbeatHour ?? 18, entity?.heartbeatMinute ?? 0)},
          style: body,
          boldStyle: TextStyle(color: SelfCareColors.teal, fontWeight: FontWeight.w800, fontSize: 18.sp),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 12.h),
        MarkedText('self_care_done_change', style: body, boldStyle: bold, textAlign: TextAlign.center),
        SizedBox(height: 22.h),
        SelfCareBox(child: Text('self_care_done_pause'.tr, style: body)),
      ],
    );
  }
}

/// 완료 화면의 체크 표시 — 튀어나오며 한 번 나타난다.
class _PopCheck extends StatelessWidget {
  const _PopCheck({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.elasticOut,
        builder: (context, t, child) => Transform.scale(scale: t, child: child),
        child: Container(
          width: 72.w,
          height: 72.w,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12)),
          child: Icon(Icons.check_rounded, size: 42.w, color: color),
        ),
      );
}
