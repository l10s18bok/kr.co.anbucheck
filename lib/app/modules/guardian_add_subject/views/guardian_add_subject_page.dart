import 'package:anbucheck/app/core/utils/invite_code_formatter.dart';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show
        FilteringTextInputFormatter,
        LengthLimitingTextInputFormatter;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/modules/guardian_add_subject/controllers/guardian_add_subject_controller.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';

/// 보호자 대상자 연결 페이지 — 시안 _1 기준
/// 인디고 테마, 고유코드(8자리)+별칭 입력, 하단 네비게이션
class GuardianAddSubjectPage extends GetWidget<GuardianAddSubjectController> {
  const GuardianAddSubjectPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: GuardianPalette.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.onSurface,
              size: 20.w,
            ),
            onPressed: () => AppNav.back(),
          ),
          title: Text(
            'add_subject_title'.tr,
            style: AppTextTheme.headlineSmall(),
          ),
        ),
        body: Column(
          children: [
            // 안내 문구 — 스크롤되지 않고 상단 고정
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.horizontalMargin,
                AppSpacing.sp6,
                AppSpacing.horizontalMargin,
                AppSpacing.md,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'add_subject_guide_title'.tr,
                      // 24 → 20(2026-12-12, 사용자 요청) — 굵기는 그대로.
                      style: AppTextTheme.headlineMedium(fw: FontWeight.w700),
                    ),
                    SizedBox(height: AppSpacing.sm),
                    Text(
                      'add_subject_guide_subtitle'.tr,
                      style: AppTextTheme.bodyMedium(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: controller.scrollController,
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.horizontalMargin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 고유 코드 입력
                    _StepLabel(
                      step: 1,
                      done: () => controller.isCodeValid,
                      child: Text(
                        'add_subject_code_label'.tr,
                        key: controller.codeKey,
                        style: AppTextTheme.labelMedium(
                          color: AppColors.onSurface,
                          fw: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: controller.codeController,
                      focusNode: controller.codeFocus,
                      // 키보드 완료/다음 키 → 별칭 입력란으로 이동
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => controller.aliasFocus.requestFocus(),
                      onChanged: controller.onCodeChanged,
                      // 안전 코드는 안부 홈 코드 카드처럼 굵고 자간을 벌려 한 글자씩 읽히게.
                      style: AppTextTheme.bodyLarge(fw: FontWeight.w700)
                          .copyWith(letterSpacing: 2),
                      keyboardType: TextInputType.visiblePassword,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      autofillHints: const [],
                      inputFormatters: [
                        // 영문자·숫자·하이픈만 입력받는다. 하이픈은 사용자가 직접 치면 3자리 직후에 그대로
                        // 보이고, 치지 않으면 4번째 글자가 들어올 때 자동으로 들어간다(InviteCodeFormatter).
                        // 비-ASCII(자국어 IME 조합 등) 입력 자체를 차단 — visiblePassword로 대부분 라틴
                        // 키보드가 강제되지만 iOS/붙여넣기 대비 방어.
                        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
                        // 대문자 변환 + 3자리 뒤 `-` 자동 삽입 + 7자리 제한(XXX-XXXX).
                        const InviteCodeFormatter(),
                      ],
                      decoration: InputDecoration(
                        hintText: '123-4567',
                        hintStyle: AppTextTheme.bodyLarge(
                          color: AppColors.textTertiary,
                        ).copyWith(letterSpacing: 2),
                        filled: true,
                        fillColor: Colors.transparent, // 종이 디자인: 입력칸도 채움 없이 테두리만
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(
                            color: Color(0xFF4355B9),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sm),

                    // 코드 안내
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 14.w,
                          color: AppColors.textTertiary,
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            'add_subject_code_info'.tr,
                            style: AppTextTheme.bodySmall(),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.sp6),

                    // 대상자 별칭
                    _StepLabel(
                      step: 2,
                      done: () => controller.isAliasValid,
                      child: Text(
                        'add_subject_alias_label'.tr,
                        key: controller.aliasKey,
                        style: AppTextTheme.labelMedium(
                          color: AppColors.onSurface,
                          fw: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: controller.aliasController,
                      focusNode: controller.aliasFocus,
                      // 완료/다음 키 → 연락처 입력란으로 이동
                      textInputAction: TextInputAction.next,
                      onSubmitted: (_) => controller.phoneFocus.requestFocus(),
                      onChanged: controller.onAliasChanged,
                      // 서버가 20자에서 절단하므로(Push 본문에 실리는 값) 입력도 맞춘다.
                      // maxLength 대신 formatter를 쓰는 이유: 글자수 카운터를 노출하지 않기 위함.
                      inputFormatters: [LengthLimitingTextInputFormatter(20)],
                      style: AppTextTheme.bodyLarge(),
                      decoration: InputDecoration(
                        hintText: 'add_subject_alias_hint'.tr,
                        hintStyle: AppTextTheme.bodyLarge(
                          color: AppColors.textTertiary,
                        ),
                        filled: true,
                        fillColor: Colors.transparent, // 종이 디자인: 입력칸도 채움 없이 테두리만
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(
                            color: Color(0xFF4355B9),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sp6),

                    // 대상자 연락처 (선택)
                    _StepLabel(
                      step: 3,
                      done: null,
                      child: Text(
                        'add_subject_phone_label'.tr,
                        key: controller.phoneKey,
                        style: AppTextTheme.labelMedium(
                          color: AppColors.onSurface,
                          fw: FontWeight.w700,
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sm),
                    TextField(
                      controller: controller.phoneController,
                      focusNode: controller.phoneFocus,
                      // 마지막 칸 — 완료 키는 키보드를 내려 [연결하기] 버튼이 보이게 한다.
                      // 앞 입력(코드·별칭)이 올바르면 버튼은 이미 활성화돼 있다(연락처는 선택 입력).
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => controller.phoneFocus.unfocus(),
                      style: AppTextTheme.bodyLarge(),
                      keyboardType: TextInputType.phone,
                      autofillHints: const [],
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9+\-\s()]'),
                        ),
                      ],
                      decoration: InputDecoration(
                        hintText: 'add_subject_phone_hint'.tr,
                        hintStyle: AppTextTheme.bodyLarge(
                          color: AppColors.textTertiary,
                        ),
                        filled: true,
                        fillColor: Colors.transparent, // 종이 디자인: 입력칸도 채움 없이 테두리만
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide(
                            color: PaperStyle.neutralLine,
                            width: PaperStyle.line,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: const BorderSide(
                            color: Color(0xFF4355B9),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.sm),

                    // 연락처 안내 — 필수 입력 사항 아님
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 14.w,
                          color: AppColors.textTertiary,
                        ),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            'add_subject_phone_info'.tr,
                            style: AppTextTheme.bodySmall(),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.sp6),

                    // 연결하기 버튼
                    SizedBox(
                      width: double.infinity,
                      height: 56.h,
                      child: Obx(() {
                        final enabled = controller.isFormValid;
                        final button = ElevatedButton(
                          onPressed: enabled
                              ? controller.connectSubject
                              : null,
                          // 종이 디자인(2026-12-12): 채움 없이 테두리에만 버튼 색, 글자는 검정 계열
                          style: ButtonStyle(
                            backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
                            elevation: const WidgetStatePropertyAll(0),
                            shadowColor: const WidgetStatePropertyAll(Colors.transparent),
                            foregroundColor: WidgetStateProperty.resolveWith((st) =>
                                st.contains(WidgetState.disabled) ? AppColors.textTertiary : AppColors.onSurface),
                            iconColor: WidgetStateProperty.resolveWith((st) =>
                                st.contains(WidgetState.disabled) ? AppColors.textTertiary : GuardianPalette.accent),
                            shape: WidgetStateProperty.resolveWith((st) => PaperStyle.buttonShape(
                                  st.contains(WidgetState.disabled) ? AppColors.outlineVariant : GuardianPalette.accent,
                                  radius: 16.r,
                                )),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.link_rounded, size: 20.w),
                              SizedBox(width: 8.w),
                              Flexible(
                                child: Text(
                                  'add_subject_connect'.tr,
                                  style: AppTextTheme.labelLarge(),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        );
                        // 입력이 다 차서 누를 수 있게 되면 테두리를 따라 빛이 돈다(다른 주 버튼과 같은 결, 2026-12-12)
                        if (!enabled) return button;
                        return RunningBorder(
                          colors: GlowPalette.gradientOf(GlowTone.neutral, dark: AppColors.isDark),
                          radius: 16.r,
                          // 얇은 기본 테두리는 버튼 모양이 이미 그린다 — 여기서는 빛줄기만.
                          baseColor: Colors.transparent,
                          baseWidth: 0,
                          child: button,
                        );
                      }),
                    ),
                    // 포커스 시 입력란이 헤더 바로 아래까지 올라갈 수 있도록 여유 공간
                    Obx(
                      () => SizedBox(
                        height: controller.isFieldFocused.value
                            ? 400.h
                            : AppSpacing.sp6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: const GuardianBottomNav(currentIndex: 1),
      ),
    );
  }
}

/// 입력 단계 라벨 — 번호 동그라미 + 라벨(종이 디자인, 2026-12-12).
/// [done]이 참이 되면 번호가 체크로 바뀌어 "이 칸은 됐다"를 보여 준다(연락처처럼 선택 칸은 null).
class _StepLabel extends StatelessWidget {
  final int step;
  final bool Function()? done;
  final Widget child;

  const _StepLabel({required this.step, required this.done, required this.child});

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    Widget badge(bool ok) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 22.w,
          height: 22.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ok ? accent : PaperStyle.iconTint(accent),
            border: Border.all(color: accent, width: PaperStyle.line),
          ),
          child: ok
              ? Icon(Icons.check_rounded, size: 14.w, color: AppColors.isDark ? const Color(0xFF1A1C1C) : Colors.white)
              : Text('$step',
                  style: AppTextTheme.labelSmall(color: accent, fw: FontWeight.w800)),
        );
    return Row(
      children: [
        done == null ? badge(false) : Obx(() => badge(done!())),
        SizedBox(width: 8.w),
        Flexible(child: child),
      ],
    );
  }
}
