import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/emergency_button.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/invite_code_share_card.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/solid_action_button.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';

/// 온보딩 목업 위젯 모음.
/// 실제 화면(safety_home / guardian_add_subject / guardian_settings / drawer)의
/// 위젯을 그대로 재사용하거나 동일한 스타일로 복제한 "정지 화면"이다.
/// 어떤 항목도 실제 동작(복사·공유·전송·연결·입력)을 수행하지 않으며,
/// 탭·포커스·커서가 절대 발생하지 않도록 IgnorePointer로 감싼다.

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
              Container(
                width: 20.w,
                height: 20.w,
                decoration: BoxDecoration(
                  color: const Color(0xFF4355B9),
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Icon(Icons.favorite_rounded, size: 13.w, color: Colors.white),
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

/// ① 안전코드 카드 — safety_home의 InviteCodeShareCard 그대로 재사용
class SafetyCodeMockup extends StatelessWidget {
  const SafetyCodeMockup({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: InviteCodeShareCard(
        inviteCode: 'EF4-PVGJ',
        isDark: Get.find<ThemeService>().isDarkMode.value,
        onCopy: _noop,
        onShare: _noop,
      ),
    );
  }
}

/// ② "도움이 필요해요" 버튼 — safety_home의 EmergencyButton 그대로 재사용
class EmergencyButtonMockup extends StatelessWidget {
  const EmergencyButtonMockup({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: EmergencyButton(
        isSending: false,
        enabled: true,
        onPressed: _noop,
      ),
    );
  }
}

/// ③ safety_home 헤더(햄버거 아이콘+"안부" 앱명, S 모드 AppBar의 leading+title과 동일) +
/// Drawer "가족 안부도 관리하기" 메뉴 항목 복제 (S → G+S 전환). 메뉴 항목이 햄버거를 눌러 연
/// Drawer 안에 있다는 맥락을 보여주기 위해 실제 헤더를 함께 표시한다.
class GsSwitchMockup extends StatelessWidget {
  const GsSwitchMockup({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.menu, size: 24.w, color: AppColors.onSurface),
            SizedBox(width: 8.w),
            Text('app_name'.tr, style: AppTextTheme.headlineSmall()),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(AppSpacing.lg),
          // 종이 디자인(2026-12-12): 채움 없이 메뉴 색(인디고) 얇은 테두리
          decoration: PaperStyle.box(line: const Color(0xFF4355B9), radius: 16.r),
          child: Row(
            children: [
              Icon(Icons.family_restroom_rounded,
                  size: 22.w, color: const Color(0xFF4355B9)),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'drawer_enable_guardian'.tr,
                  style: AppTextTheme.bodyLarge(color: const Color(0xFF4355B9)),
                ),
              ),
              Icon(Icons.chevron_right_rounded,
                  size: 22.w, color: AppColors.onSurfaceVariant),
            ],
          ),
        ),
      ],
    );
  }
}

/// ④ 대상자 추가 화면 복제 — 고유 코드 입력 + 별칭 입력 + 연결하기 버튼
/// guardian_add_subject_page.dart와 동일한 InputDecoration/버튼 스타일.
/// 실제 TextField/ElevatedButton을 사용하되 IgnorePointer + readOnly로
/// 절대 포커스·커서·탭이 발생하지 않도록 이중 차단한다.
class AddSubjectMockup extends StatelessWidget {
  const AddSubjectMockup({super.key});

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
            decoration: _decoration(hintText: '123-4567').copyWith(
              hintStyle: AppTextTheme.bodyLarge(color: AppColors.textTertiary)
                  .copyWith(letterSpacing: 2),
            ),
          ),
          SizedBox(height: AppSpacing.sp6),
          _MockStepLabel(step: 2, label: 'add_subject_alias_label'.tr),
          SizedBox(height: AppSpacing.sm),
          TextField(
            readOnly: true,
            style: AppTextTheme.bodyLarge(),
            decoration: _decoration(hintText: 'add_subject_alias_hint'.tr),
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

/// ⑥ 보호자 알림 목록 화면 헤더("알림" 아이콘+타이틀, guardian_notifications_page의 AppBar title Row와
/// 동일) + 주의 등급 카드·걸음수 활동 정보 카드 복제 (guardian_notifications_page._NotificationCard와
/// 동일한 배경색·아이콘·라벨 스타일). 카드 두 개는 각각 애니메이션이 걸리므로 정적 목업만 노출하고
/// 진입 애니메이션(순차 슬라이드다운)은 이 위젯 자체가 StatefulWidget으로 소유한다 — 다른 스텝처럼
/// OnboardingIllustration에서 단일 진입 애니메이션으로 감싸는 방식으로는 두 카드의 시간차를 표현할 수
/// 없기 때문.
class NotificationsPreviewMockup extends StatefulWidget {
  const NotificationsPreviewMockup({super.key});

  @override
  State<NotificationsPreviewMockup> createState() => _NotificationsPreviewMockupState();
}

class _NotificationsPreviewMockupState extends State<NotificationsPreviewMockup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _cautionProgress;
  late final Animation<double> _stepsProgress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();
    _cautionProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
    );
    _stepsProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.notifications_rounded, size: 22.w, color: AppColors.onSurface),
            SizedBox(width: 8.w),
            Text('notifications_title'.tr, style: AppTextTheme.headlineSmall()),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _slideDown(_cautionProgress.value,
              child: const _MiniNotificationCard(
                labelKey: 'notifications_level_caution',
                bodyKey: 'noti_caution_suspicious_body',
                icon: Icons.info_rounded,
                color: Color(0xFFFFC107),
                alert: true,
              )),
        ),
        SizedBox(height: AppSpacing.md),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _slideDown(_stepsProgress.value,
              child: _MiniNotificationCard(
                labelKey: 'notifications_level_info',
                bodyKey: 'noti_steps_body',
                bodyParams: {'steps': NumberText.format(3482)},
                icon: Icons.directions_walk_rounded,
                color: const Color(0xFF4355B9),
              )),
        ),
      ],
    );
  }

  Widget _slideDown(double progress, {required Widget child}) {
    return Opacity(
      opacity: progress,
      child: Transform.translate(
        offset: Offset(0, -24.h * (1 - progress)),
        child: child,
      ),
    );
  }
}

class _MiniNotificationCard extends StatelessWidget {
  final String labelKey;
  final String bodyKey;
  final Map<String, String>? bodyParams;
  final IconData icon;
  final Color color;

  /// 주의·경고·긴급 — 실제 알림 카드처럼 옅은 등급 바탕 + 왼쪽 굵은 테두리.
  final bool alert;

  const _MiniNotificationCard({
    required this.labelKey,
    required this.bodyKey,
    this.bodyParams,
    required this.icon,
    required this.color,
    this.alert = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppSpacing.md),
      // 종이 디자인(2026-12-12): guardian_notifications_page._NotificationCard와 같은 문법
      decoration: alert
          ? BoxDecoration(
              color: AppColors.isDark ? const Color(0xFF2E2E00) : const Color(0xFFFFF4B8),
              borderRadius: BorderRadius.circular(16.r),
              border: Border(
                left: BorderSide(color: color, width: 4.w),
                top: BorderSide(color: color, width: PaperStyle.lineStrong),
                right: BorderSide(color: color, width: PaperStyle.lineStrong),
                bottom: BorderSide(color: color, width: PaperStyle.lineStrong),
              ),
            )
          : PaperStyle.box(line: color, radius: 16.r),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32.w,
            height: 32.w,
            decoration: BoxDecoration(
              color: PaperStyle.iconTint(color),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18.w, color: color),
          ),
          SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  labelKey.tr,
                  style: AppTextTheme.labelSmall(color: color, fw: FontWeight.w700),
                ),
                SizedBox(height: 2.h),
                Text(
                  bodyParams != null ? bodyKey.trParams(bodyParams!) : bodyKey.tr,
                  style: AppTextTheme.bodyMedium(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ⑤ 보호자 설정 화면 헤더("설정" 아이콘+타이틀, guardian_settings_page의 AppBar title Row와 동일)
/// + "내 안전 코드 생성" 버튼 복제 (guardian_settings_page._buildGsButton).
/// 버튼이 설정 화면 안에 있다는 맥락을 보여주기 위해 실제 헤더를 함께 표시한다.
class GsEnableMockup extends StatelessWidget {
  const GsEnableMockup({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.settings_rounded, size: 22.w, color: AppColors.onSurface),
            SizedBox(width: 8.w),
            Text('settings_title'.tr, style: AppTextTheme.headlineSmall()),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        // 설정 화면의 실제 버튼과 동일한 솔리드 액션 버튼(Teal 톤).
        // 설정 쪽 스타일이 바뀌면 이 목업도 함께 바꿔야 온보딩이 존재하지 않는
        // 화면을 보여주지 않는다.
        IgnorePointer(child: _buildButton()),
      ],
    );
  }

  Widget _buildButton() {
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
