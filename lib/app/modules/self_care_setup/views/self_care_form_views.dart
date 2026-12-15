import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/local_date_text.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/widgets/marked_text.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_contact_form.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_contact_dialog.dart';

/// 칸 아래의 주황 오류 글
class SelfCareErrorText extends StatelessWidget {
  const SelfCareErrorText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: 6.h),
        child: Semantics(
          liveRegion: true,
          child: Text(
            text,
            style: AppTextTheme.bodySmall(color: SelfCareColors.orange, fw: FontWeight.w700)
                .copyWith(fontSize: 13.sp),
          ),
        ),
      );
}

/// "5일" — 일수 표기(언어별 단수·복수는 [NumberText]가 고른다)
String selfCareDaysText(int days) => NumberText.isArabic
    ? NumberText.trAr('self_care_days', 'days', days)
    : NumberText.tr('self_care_days', 'days', days);

/// 연락할 때 — 날짜 버튼 6개 + 직접 입력 + 실제 연락 날짜
class SelfCareDaysFields extends StatelessWidget {
  const SelfCareDaysFields({super.key, required this.form});

  final SelfCareDaysForm form;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final days = form.days.value;
      final custom = form.isCustom.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) SizedBox(height: 8.h),
            Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) SizedBox(width: 8.w),
                  Expanded(
                    child: SelfCareOutlineButton(
                      label: selfCareDaysText(SelfCareDaysForm.presets[row * 3 + i]),
                      selected: !custom && days == SelfCareDaysForm.presets[row * 3 + i],
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        form.pick(SelfCareDaysForm.presets[row * 3 + i]);
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
          SizedBox(height: 12.h),
          Row(
            children: [
              Flexible(
                child: Text('self_care_days_custom'.tr,
                    style: AppTextTheme.bodyMedium(color: AppColors.textPrimary, fw: FontWeight.w700)),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: SelfCareField(
                  controller: form.customController,
                  semanticLabel: 'self_care_days_custom'.tr,
                  hint: '${SelfCareEntity.minDays}~${SelfCareEntity.maxDays}',
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(2),
                  ],
                  onChanged: form.onCustomChanged,
                ),
              ),
              SizedBox(width: 8.w),
              Text('self_care_days_unit'.tr,
                  style: AppTextTheme.bodyMedium(color: AppColors.textPrimary, fw: FontWeight.w700)),
            ],
          ),
          if (form.outOfRange.value) SelfCareErrorText('self_care_days_error'.tr),
          SizedBox(height: 14.h),
          if (days != null) ...[
            SelfCareBox(
              line: GuardianPalette.accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MarkedText(
                    'self_care_days_result',
                    params: {'days': '$days'},
                    style: AppTextTheme.bodyMedium(color: AppColors.textSecondary).copyWith(height: 1.5),
                    boldStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 10.h),
                  _MailText(days >= SelfCareEntity.dailyEmailFromDays
                      ? 'self_care_days_mail_daily'
                      : 'self_care_days_mail_once'),
                  for (final key in const ['self_care_days_mail_yes', 'self_care_days_mail_no'])
                    Padding(
                      padding: EdgeInsets.only(top: 4.h),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('· ', style: _MailText.style),
                          Expanded(child: _MailText(key)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
          ],
          SelfCareNote('self_care_days_hint'.tr),
        ],
      );
    });
  }
}

/// 연락하기 전 내 이메일로 묻는다는 설명 — 물을 때, 눌렀을 때, 누르지 않았을 때
class _MailText extends StatelessWidget {
  const _MailText(this.textKey);

  final String textKey;

  static TextStyle get style => AppTextTheme.bodySmall(color: AppColors.textSecondary).copyWith(fontSize: 13.sp, height: 1.5);

  @override
  Widget build(BuildContext context) => MarkedText(
        textKey,
        style: style,
        boldStyle: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
      );
}

/// 내 이메일 + 인증번호
class SelfCareEmailFields extends StatelessWidget {
  const SelfCareEmailFields({super.key, required this.form});

  final SelfCareEmailForm form;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final verified = form.isVerified;
      final cooldown = form.cooldown.value;
      final String buttonLabel;
      if (cooldown > 0) {
        buttonLabel = 'self_care_code_resend_in'
            .trParams({'time': '${cooldown ~/ 60}:${(cooldown % 60).toString().padLeft(2, '0')}'});
      } else if (form.codeSent.value) {
        buttonLabel = 'self_care_code_resend'.tr;
      } else {
        buttonLabel = 'self_care_code_get'.tr;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelfCareField(
            label: 'self_care_my_email'.tr,
            controller: form.emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
            onChanged: form.onEmailChanged,
          ),
          if (!verified) ...[
            SizedBox(height: 8.h),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SelfCareField(
                    controller: form.codeController,
                    focusNode: form.codeFocus,
                    hint: 'self_care_code_hint'.tr,
                    semanticLabel: 'self_care_code_hint'.tr,
                    keyboardType: TextInputType.number,
                    enabled: form.codeSent.value,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    onChanged: form.onCodeChanged,
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: SelfCareOutlineButton(
                    label: buttonLabel,
                    height: 52.h,
                    onPressed: form.canSend ? form.sendCode : null,
                  ),
                ),
              ],
            ),
          ],
          if (verified)
            Padding(
              padding: EdgeInsets.only(top: 6.h),
              child: Semantics(
                liveRegion: true,
                child: Text('✓ ${'self_care_email_verified'.tr}',
                    style: AppTextTheme.bodySmall(color: SelfCareColors.teal, fw: FontWeight.w700)
                        .copyWith(fontSize: 13.sp)),
              ),
            ),
          if (form.errorKey.value != null) SelfCareErrorText(form.errorKey.value!.tr),
          SizedBox(height: 6.h),
          SelfCareNote('self_care_my_email_note'.tr),
        ],
      );
    });
  }
}

/// 연락받을 분 목록 — 추가 버튼과 한 줄씩 고치기·지우기
class SelfCareContactsFields extends StatelessWidget {
  const SelfCareContactsFields({super.key, required this.form, required this.myEmail});

  final SelfCareContactsForm form;

  /// 내 이메일(Obx 안에서 읽는다) — 같은 주소를 연락받을 분으로 넣지 못하게 한다.
  final String Function() myEmail;

  Future<void> _open({int? at}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final list = form.contacts.toList();
    final result = await SelfCareContactDialog.show(
      options: Get.find<SelfCareService>().options,
      myEmail: myEmail(),
      others: [
        for (var i = 0; i < list.length; i++)
          if (i != at) list[i],
      ],
      initial: at == null ? null : list[at],
    );
    if (result != null) form.put(result, at: at);
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final list = form.contacts;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('self_care_contact'.tr,
                      style: AppTextTheme.labelMedium(color: AppColors.onSurface, fw: FontWeight.w700)),
                ),
                SelfCareNote('${list.length} / ${SelfCareEntity.maxContacts}'),
              ],
            ),
            SizedBox(height: 6.h),
            if (list.isNotEmpty) ...[
              SelfCareBox(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++)
                      _ContactRow(
                        contact: list[i],
                        last: i == list.length - 1,
                        onTap: () => _open(at: i),
                        onDelete: () => form.removeAt(i),
                      ),
                  ],
                ),
              ),
              if (form.canAdd) SizedBox(height: 8.h),
            ],
            if (form.canAdd) SelfCareOutlineButton(label: '＋ ${'self_care_contact_add'.tr}', onPressed: _open),
            if (form.hasEmail(myEmail())) SelfCareErrorText('self_care_contact_same'.tr),
            SizedBox(height: 8.h),
            SelfCareNote('self_care_contact_note'.tr),
          ],
        );
      });
}

/// 연락받을 분 한 줄
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact, required this.last, required this.onTap, required this.onDelete});

  final SelfCareContact contact;
  final bool last;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// 주소 아래에 남기는 기록 — "전달되지 않음 · 12월 14일 오후 6:12"
  static String? record(SelfCareContact contact) {
    final at = contact.statusAt;
    return switch (contact.status) {
      SelfCareContactStatus.bounced => [
          'self_care_record_bounced'.tr,
          if (at != null) LocalDateText.monthDayTime(at),
        ].join(' · '),
      SelfCareContactStatus.refused => [
          'self_care_record_refused'.tr,
          if (at != null) LocalDateText.monthDay(at),
        ].join(' · '),
      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final warning = record(contact);
    return Container(
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: SelfCareColors.divider))),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: BoxConstraints(minHeight: 56.h),
                padding: EdgeInsetsDirectional.fromSTEB(14.w, 8.h, 4.w, 8.h),
                child: Row(
                  children: [
                    Icon(selfCareMethodIcon(contact.method), size: 20.w, color: GuardianPalette.accent),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            // 긴 주소는 글자 중간이 아니라 @ 뒤에서 줄이 바뀌게 한다(폭 0 공백).
                            contact.value.replaceFirst('@', '@\u200B'),
                            semanticsLabel: contact.value,
                            textDirection: TextDirection.ltr,
                            style: AppTextTheme.bodyMedium(color: AppColors.textPrimary),
                          ),
                          SelfCareNote(selfCareMethodName(contact.method)),
                          if (warning != null)
                            Text(
                              warning,
                              style: AppTextTheme.bodySmall(color: SelfCareColors.orange, fw: FontWeight.w700)
                                  .copyWith(fontSize: 13.sp, height: 1.4),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onDelete,
            tooltip: 'common_delete'.tr,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.delete_outline_rounded, size: 22.w, color: AppColors.error),
          ),
        ],
      ),
    );
  }
}

/// 연락받을 분을 방법별로 센 글 — "이메일 1 · 문자 1"
String selfCareContactsSummary(List<SelfCareContact> contacts) => [
      for (final method in SelfCareMethod.values)
        if (contacts.where((c) => c.method == method).length case final count when count > 0)
          '${selfCareMethodName(method)} $count',
    ].join(' · ');

/// 다음·확인 버튼 아래의 작은 글자 버튼 — [다른 사람에게 연락하지 않기]
class SelfCareSkipButton extends StatelessWidget {
  const SelfCareSkipButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: accent),
      child: Text(
        'self_care_solo'.tr,
        textAlign: TextAlign.center,
        style: AppTextTheme.labelMedium(color: accent, fw: FontWeight.w700)
            .copyWith(decoration: TextDecoration.underline, decorationColor: accent),
      ),
    );
  }
}

/// 전할 글 칸(글자 수·링크 오류 포함)
class SelfCareMessageField extends StatelessWidget {
  const SelfCareMessageField({super.key, required this.form, this.below});

  final SelfCareMessageForm form;

  /// 글 아래에 덧붙는 것(수정 화면의 위치 링크)
  final Widget? below;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelfCareField(
            label: 'self_care_message'.tr,
            controller: form.messageController,
            hint: 'self_care_message_hint'.tr,
            maxLines: 7,
            keyboardType: TextInputType.multiline,
            inputFormatters: [LengthLimitingTextInputFormatter(SelfCareEntity.messageMax)],
            onChanged: form.onMessageChanged,
          ),
          if (below != null) below!,
          SizedBox(height: 4.h),
          Obx(() => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: SelfCareNote('self_care_message_note'.tr)),
                      SizedBox(width: 8.w),
                      SelfCareNote('${form.message.value.characters.length} / ${SelfCareEntity.messageMax}'),
                    ],
                  ),
                  if (form.hasLink) SelfCareErrorText('self_care_message_link'.tr),
                ],
              )),
        ],
      );
}

/// 닉네임 칸
class SelfCareNicknameField extends StatelessWidget {
  const SelfCareNicknameField({super.key, required this.form, required this.label});

  final SelfCareMessageForm form;
  final String label;

  @override
  Widget build(BuildContext context) => SelfCareField(
        label: label,
        controller: form.nicknameController,
        hint: 'self_care_nickname_hint'.tr,
        textInputAction: TextInputAction.done,
        inputFormatters: [LengthLimitingTextInputFormatter(SelfCareEntity.nicknameMax)],
        onChanged: form.onNicknameChanged,
      );
}
