import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/local_date_text.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_edit/controllers/self_care_edit_controller.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_form_views.dart';

class SelfCareEditPage extends GetView<SelfCareEditController> {
  const SelfCareEditPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final section = controller.section.value;
      final entity = controller.saved.value;
      return PopScope(
        canPop: section == SelfCareEditSection.main,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) controller.back();
        },
        child: entity == null
            ? _Loading(controller)
            : section == SelfCareEditSection.main
                ? entity.isSolo
                    ? _Solo(controller, entity, key: const ValueKey('solo'))
                    : _Main(controller, entity, key: const ValueKey('main'))
                : _Section(controller, section, key: ValueKey(section)),
      );
    });
  }
}

class _Loading extends StatelessWidget {
  const _Loading(this.controller);

  final SelfCareEditController controller;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: GuardianPalette.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.onSurface, size: 20.w),
            onPressed: controller.back,
          ),
          title: Text('self_care_edit_title'.tr, style: AppTextTheme.headlineSmall()),
        ),
        body: Center(
          child: Obx(() => controller.loadFailed.value
              ? Padding(
                  padding: EdgeInsets.all(AppSpacing.horizontalMargin),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('self_care_load_failed'.tr,
                          textAlign: TextAlign.center,
                          style: AppTextTheme.bodyLarge(color: AppColors.textSecondary)),
                      SizedBox(height: 16.h),
                      SelfCareOutlineButton(label: 'self_care_retry'.tr, onPressed: controller.load),
                    ],
                  ),
                )
              : CircularProgressIndicator(color: GuardianPalette.accent)),
        ),
      );
}

class _Main extends StatelessWidget {
  const _Main(this.controller, this.entity, {super.key});

  final SelfCareEditController controller;
  final SelfCareEntity entity;

  @override
  Widget build(BuildContext context) {
    final rowPadding = EdgeInsets.symmetric(horizontal: 14.w, vertical: 2.h);
    return SelfCareScaffold(
      title: 'self_care_edit_title'.tr,
      onBack: controller.back,
      footer: Obx(() => SelfCareStepButton(
            label: 'common_save'.tr,
            icon: Icons.check_rounded,
            step: 3,
            enabled: controller.canSave || controller.saving.value,
            busy: controller.saving.value,
            onPressed: controller.save,
          )),
      children: [
        // 일부만 닿지 않으면 그 줄에만 적고, 모두 닿지 않을 때만 위에서 알린다.
        if (entity.isContactBlocked) ...[
          _Alert(
            title: entity.contacts.every((c) => c.status == SelfCareContactStatus.refused)
                ? 'self_care_refused_title'.tr
                : 'self_care_bounced_title'.tr,
            body: 'self_care_contact_problem_body'.tr,
          ),
          SizedBox(height: 12.h),
        ],
        _NotificationsOff(controller),
        Obx(() {
          final change = 'self_care_change'.tr;
          return SelfCareBox(
            padding: rowPadding,
            child: Column(
              children: [
                SelfCareRow(
                  label: 'self_care_when'.tr,
                  sub: 'self_care_when_value'.trParams({'days': '${controller.days.value}'}),
                  trailing: change,
                  onTap: () => controller.open(SelfCareEditSection.days),
                ),
                SelfCareRow(
                  label: 'self_care_my_email'.tr,
                  sub: controller.myEmail.value,
                  trailing: change,
                  onTap: () => controller.open(SelfCareEditSection.myEmail),
                ),
                SelfCareRow(
                  label: 'self_care_contact'.tr,
                  sub: selfCareContactsSummary(controller.contacts),
                  // 고친 줄은 기록이 사라지므로 남은 줄만 본다
                  warning: controller.contacts.any((c) => c.hasProblem) ? 'self_care_contact_check'.tr : null,
                  trailing: change,
                  last: true,
                  onTap: () => controller.open(SelfCareEditSection.contacts),
                ),
              ],
            ),
          );
        }),
        SizedBox(height: 16.h),
        SelfCareNicknameField(form: controller.messageForm, label: 'self_care_nickname_short_label'.tr),
        SizedBox(height: 16.h),
        SelfCareMessageField(
          form: controller.messageForm,
          below: entity.lastLocation == null
              ? null
              : Obx(() => controller.includeLocation.value
                  ? _LocationLink(entity.lastLocation!, onTap: controller.openLastLocation)
                  : const SizedBox.shrink()),
        ),
        if (entity.lastLocation != null) ...[
          SizedBox(height: 12.h),
          Obx(() => SelfCareCheckRow(
                checked: controller.includeLocation.value,
                onTap: controller.includeLocation.toggle,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('self_care_include_location'.tr,
                        style: AppTextTheme.bodyMedium(color: AppColors.textPrimary, fw: FontWeight.w700)),
                    if (entity.lastLocation!.capturedAt != null)
                      SelfCareNote('self_care_location_sent_at'
                          .trParams({'time': LocalDateText.monthDayTime(entity.lastLocation!.capturedAt!)})),
                  ],
                ),
              )),
        ],
        SizedBox(height: 16.h),
        SelfCareBox(
          padding: rowPadding,
          child: Column(
            children: [
              SelfCareRow(label: 'self_care_preview_row'.tr, chevron: true, onTap: controller.openPreview),
              SelfCareRow(label: 'self_care_test_row'.tr, chevron: true, onTap: controller.sendTestEmail),
              ..._pauseAndStop(controller, entity),
            ],
          ),
        ),
      ],
    );
  }
}

/// 다른 사람에게 연락하지 않고 쓰는 사람의 수정 화면 — 고칠 값이 없어 [저장]도 없다.
class _Solo extends StatelessWidget {
  const _Solo(this.controller, this.entity, {super.key});

  final SelfCareEditController controller;
  final SelfCareEntity entity;

  @override
  Widget build(BuildContext context) {
    final rowPadding = EdgeInsets.symmetric(horizontal: 14.w, vertical: 2.h);
    return SelfCareScaffold(
      title: 'self_care_edit_title'.tr,
      onBack: controller.back,
      footer: const SizedBox.shrink(),
      children: [
        _NotificationsOff(controller),
        SelfCareBox(
          padding: rowPadding,
          child: Column(
            children: [
              SelfCareRow(label: 'self_care_ask_where'.tr, sub: 'self_care_my_phone'.tr),
              SelfCareRow(
                label: 'self_care_contact'.tr,
                sub: 'self_care_none'.tr,
                trailing: 'self_care_add'.tr,
                last: true,
                onTap: controller.addContacts,
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),
        SelfCareBox(padding: rowPadding, child: Column(children: _pauseAndStop(controller, entity))),
      ],
    );
  }
}

/// 이 휴대폰의 알림이 꺼져 있을 때만 — 매일 묻는 알림을 볼 수 없다
class _NotificationsOff extends StatelessWidget {
  const _NotificationsOff(this.controller);

  final SelfCareEditController controller;

  @override
  Widget build(BuildContext context) => Obx(() => controller.notificationsOff.value
      ? Padding(
          padding: EdgeInsets.only(bottom: 12.h),
          child: _Alert(
            title: 'self_care_noti_off_title'.tr,
            body: 'self_care_noti_off_body'.tr,
            actionLabel: 'permission_go_to_settings'.tr,
            onAction: controller.openNotificationSettings,
          ),
        )
      : const SizedBox.shrink());
}

/// 화면 맨 아래의 두 줄 — 잠시 멈추기, 그만두기
List<Widget> _pauseAndStop(SelfCareEditController controller, SelfCareEntity entity) => [
      _PauseRow(controller, entity),
      SelfCareRow(label: 'self_care_stop_confirm'.tr, chevron: true, last: true, onTap: controller.askStop),
    ];

/// 잠시 멈추기 ↔ 다시 시작하기
class _PauseRow extends StatelessWidget {
  const _PauseRow(this.controller, this.entity);

  final SelfCareEditController controller;
  final SelfCareEntity entity;

  @override
  Widget build(BuildContext context) {
    final paused = entity.status == SelfCareStatus.paused;
    return SelfCareRow(
      label: paused ? 'self_care_resume_row'.tr : 'self_care_pause_row'.tr,
      sub: paused ? 'self_care_menu_paused'.tr : null,
      chevron: true,
      onTap: paused ? controller.resumeNow : controller.askPause,
    );
  }
}

class _Alert extends StatelessWidget {
  const _Alert({required this.title, required this.body, this.actionLabel, this.onAction});

  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => SelfCareBox(
        line: SelfCareColors.orange,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: AppTextTheme.bodyLarge(color: SelfCareColors.orange, fw: FontWeight.w700)),
            SizedBox(height: 2.h),
            Text(body, style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5)),
            if (actionLabel != null) ...[
              SizedBox(height: 10.h),
              SelfCareOutlineButton(label: actionLabel!, line: SelfCareColors.orange, onPressed: onAction),
            ],
          ],
        ),
      );
}

/// 전할 글 아래의 지도 링크 — 연락할 때 이 위치도 함께 보낸다
class _LocationLink extends StatelessWidget {
  const _LocationLink(this.location, {required this.onTap});

  final SelfCareLocation location;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = AppTextTheme.bodyMedium(color: GuardianPalette.accent, fw: FontWeight.w700);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        child: Text.rich(TextSpan(
          style: style,
          children: [
            const TextSpan(text: '📍 '),
            TextSpan(
              text: 'self_care_location_link'.tr,
              style: TextStyle(decoration: TextDecoration.underline, decorationColor: GuardianPalette.accent),
            ),
            if (location.capturedAt != null) TextSpan(text: ' · ${LocalDateText.monthDayTime(location.capturedAt!)}'),
          ],
        )),
      ),
    );
  }
}

/// [바꾸기]로 연 칸 하나 — 등록 화면과 같은 입력칸을 쓴다
class _Section extends StatelessWidget {
  const _Section(this.controller, this.section, {super.key});

  final SelfCareEditController controller;
  final SelfCareEditSection section;

  @override
  Widget build(BuildContext context) => SelfCareScaffold(
        title: switch (section) {
          SelfCareEditSection.days => 'self_care_when'.tr,
          SelfCareEditSection.myEmail => 'self_care_my_email'.tr,
          _ => 'self_care_contact'.tr,
        },
        onBack: controller.back,
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() => SelfCareStepButton(
                  label: 'common_confirm'.tr,
                  icon: Icons.check_rounded,
                  step: 3,
                  enabled: controller.canApplySection,
                  onPressed: controller.applySection,
                )),
            if (section == SelfCareEditSection.contacts) SelfCareSkipButton(onPressed: controller.askSolo),
          ],
        ),
        children: switch (section) {
          SelfCareEditSection.days => [
              SelfCareHeadline('self_care_days_headline'.tr),
              SizedBox(height: 16.h),
              SelfCareDaysFields(form: controller.daysForm),
            ],
          SelfCareEditSection.myEmail => [
              SizedBox(height: 8.h),
              SelfCareEmailFields(form: controller.emailForm),
              Obx(() =>
                  controller.isMyEmailInContacts ? SelfCareErrorText('self_care_contact_same'.tr) : const SizedBox.shrink()),
            ],
          _ => [
              SizedBox(height: 8.h),
              SelfCareContactsFields(form: controller.contactsForm, myEmail: () => controller.myEmail.value),
              Obx(() => controller.contactsForm.isValid
                  ? const SizedBox.shrink()
                  : SelfCareErrorText('self_care_contact_need'.tr)),
            ],
        },
      );
}
