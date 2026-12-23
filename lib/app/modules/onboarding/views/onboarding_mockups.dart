import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/solid_action_button.dart';

/// 온보딩 무대에 쓰는 복제 위젯 — 실제 위젯을 그대로 쓸 수 없는 것만 같은 모양으로 옮겨 그린다.
/// 어떤 항목도 실제 동작을 하지 않는다(무대 전체가 IgnorePointer 안에 있다).

void _noop() {}

/// 실제 OS 푸시 알림 배너 디자인을 그대로 재현한 목업(앱 아이콘+앱명+시각, 굵은 제목, 본문).
/// 앱 내부 카드들과 달리 OS 알림 배너는 실제로 그림자/부유 형태이므로 여기서만 그림자를 허용한다.
class PushNotificationMockup extends StatelessWidget {
  final String title;
  final String body;

  const PushNotificationMockup({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300.w,
      padding: EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.isDark ? const Color(0xFF2C2C2E) : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5.r),
                child: Image.asset('assets/icon/app_icon_512.png', width: 20.w, height: 20.w, cacheWidth: 96),
              ),
              SizedBox(width: 6.w),
              Text('app_name'.tr,
                  style: AppTextTheme.labelSmall(
                      color: AppColors.textTertiary, fw: FontWeight.w600)),
              SizedBox(width: 6.w),
              Text('onboarding_push_now'.tr,
                  style: AppTextTheme.labelSmall(color: AppColors.textTertiary)),
            ],
          ),
          SizedBox(height: 4.h),
          Text(title, style: AppTextTheme.bodyLarge(fw: FontWeight.w700)),
          SizedBox(height: 2.h),
          Text(
            body,
            style: AppTextTheme.bodyMedium(color: AppColors.onSurfaceVariant),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// 안부 홈 메뉴의 "가족 안부도 관리하기" 항목 복제 (S → G+S 전환)
class GsSwitchButton extends StatelessWidget {
  const GsSwitchButton({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(AppSpacing.lg),
        // 종이 디자인(2026-12-12): 채움 없이 메뉴 색(인디고) 얇은 테두리
        decoration: PaperStyle.box(line: const Color(0xFF4355B9), radius: 16.r),
        child: Row(
          children: [
            Icon(Icons.family_restroom_rounded, size: 22.w, color: const Color(0xFF4355B9)),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text('drawer_enable_guardian'.tr, style: AppTextTheme.bodyLarge(color: const Color(0xFF4355B9))),
            ),
            Icon(Icons.chevron_right_rounded, size: 22.w, color: AppColors.onSurfaceVariant),
          ],
        ),
      );
}

/// ④ 대상자 추가 화면 복제 — 고유 코드 입력 + 별칭 입력 + 연결하기 버튼
/// guardian_add_subject_page.dart와 동일한 InputDecoration/버튼 스타일.
/// 실제 TextField/ElevatedButton을 사용하되 IgnorePointer + readOnly로
/// 절대 포커스·커서·탭이 발생하지 않도록 이중 차단한다.
class AddSubjectMockup extends StatelessWidget {
  const AddSubjectMockup({super.key, this.code = '', this.alias = ''});

  /// 지금까지 적힌 글자 — 비어 있으면 힌트가 보인다.
  final String code, alias;

  InputDecoration _decoration({String? hintText}) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: AppTextTheme.bodyLarge(color: AppColors.textTertiary),
      // 종이 디자인(2026-12-12): 실제 대상자 연결 화면과 같은 채움 없는 입력칸
      filled: true,
      fillColor: Colors.transparent,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: PaperStyle.neutralLine, width: PaperStyle.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: PaperStyle.neutralLine, width: PaperStyle.line),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _MockStepLabel(step: 1, label: 'add_subject_code_label'.tr),
          SizedBox(height: AppSpacing.sm),
          TextField(
            readOnly: true,
            style: AppTextTheme.bodyLarge(fw: FontWeight.w700).copyWith(letterSpacing: 2),
            decoration: _decoration(hintText: code.isEmpty ? '123-4567' : code).copyWith(
              hintStyle: (code.isEmpty
                      ? AppTextTheme.bodyLarge(color: AppColors.textTertiary)
                      : AppTextTheme.bodyLarge(fw: FontWeight.w700))
                  .copyWith(letterSpacing: 2),
            ),
          ),
          SizedBox(height: AppSpacing.sp6),
          _MockStepLabel(step: 2, label: 'add_subject_alias_label'.tr),
          SizedBox(height: AppSpacing.sm),
          TextField(
            readOnly: true,
            style: AppTextTheme.bodyLarge(),
            decoration: alias.isEmpty
                ? _decoration(hintText: 'add_subject_alias_hint'.tr)
                : _decoration(hintText: alias).copyWith(hintStyle: AppTextTheme.bodyLarge(fw: FontWeight.w700)),
          ),
          SizedBox(height: AppSpacing.sp8),
          SizedBox(
            width: double.infinity,
            height: 56.h,
            child: ElevatedButton(
              onPressed: _noop,
              // 종이 디자인: 실제 화면의 활성 버튼과 같은 채움 없는 강조색 테두리
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: AppColors.onSurface,
                shadowColor: Colors.transparent,
                shape: PaperStyle.buttonShape(GuardianPalette.accent, radius: 16.r),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.link_rounded, size: 20.w, color: GuardianPalette.accent),
                  SizedBox(width: 8.w),
                  Text('add_subject_connect'.tr, style: AppTextTheme.labelLarge()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 설정 화면의 [내 안전 코드 생성] 버튼 복제 (guardian_settings_page._buildGsButton).
/// 설정 쪽 스타일이 바뀌면 이 목업도 함께 바꿔야 온보딩이 존재하지 않는 화면을 보여주지 않는다.
class GsEnableButton extends StatelessWidget {
  const GsEnableButton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Get.find<ThemeService>().isDarkMode.value;
    final fill = SolidActionButton.tonalFill(isDark);
    final accent = SolidActionButton.tonalAccent(isDark);
    return SolidActionButton(
      icon: Icons.shield_rounded,
      label: 'gs_enable_button'.tr,
      description: 'gs_enable_button_desc'.tr,
      gradient: [fill, fill],
      borderColor: accent.withValues(alpha: 0.45),
      foregroundColor: accent,
      iconBackgroundColor: SolidActionButton.tonalBadge(isDark),
      iconColor: accent,
      // 바탕 투명 + 테두리를 따라 도는 빛(2026-12-12 사용자 요청) — 청록 계열.
      runningBorder: GlowPalette.gradientOf(GlowTone.success, dark: isDark),
      isBusy: false,
      enabled: true,
      onPressed: _noop,
    );
  }
}

/// 대상자 연결 화면의 단계 라벨(번호 동그라미 + 라벨) 복제 — 목업은 입력이 없어 번호만 보인다.
class _MockStepLabel extends StatelessWidget {
  final int step;
  final String label;
  const _MockStepLabel({required this.step, required this.label});

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return Row(
      children: [
        Container(
          width: 22.w,
          height: 22.w,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: PaperStyle.iconTint(accent),
            border: Border.all(color: accent, width: PaperStyle.line),
          ),
          child: Text('$step',
              style: AppTextTheme.labelSmall(color: accent, fw: FontWeight.w800)),
        ),
        SizedBox(width: 8.w),
        Flexible(
          child: Text(label,
              style: AppTextTheme.labelMedium(color: AppColors.onSurface, fw: FontWeight.w700)),
        ),
      ],
    );
  }
}
