import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/widgets/heartbeat_schedule_tile.dart';
import 'package:anbucheck/app/modules/guardian_notification_settings/controllers/guardian_notification_settings_controller.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';

/// 보호자 알림 설정 페이지 — 시안 _2 기준
class GuardianNotificationSettingsPage extends GetWidget<GuardianNotificationSettingsController> {
  const GuardianNotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GuardianPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, color: AppColors.onSurface, size: 20.w),
          onPressed: () => AppNav.back(),
        ),
        title: Text('notification_settings_title'.tr, style: AppTextTheme.headlineSmall()),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
        child: Obx(
          () => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: AppSpacing.lg),

              // 푸시 알림 섹션
              Text(
                'notification_settings_push'.tr,
                style: AppTextTheme.labelMedium(color: AppColors.textTertiary, fw: FontWeight.w600),
              ),
              SizedBox(height: AppSpacing.md),

              // 전체 알림 받기
              Container(
                padding: EdgeInsets.all(AppSpacing.lg),
                decoration: PaperStyle.box(radius: 16.r),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('notification_settings_all'.tr, style: AppTextTheme.bodyLarge(fw: FontWeight.w600)),
                          SizedBox(height: 2.h),
                          Text(
                            'notification_settings_all_desc'.tr,
                            style: AppTextTheme.bodySmall(color: AppColors.textTertiary),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: controller.allNotifications.value,
                      onChanged: controller.toggleAll,
                      activeThumbColor: const Color(0xFF4355B9),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppSpacing.sp6),

              // 등급별 알림 설정
              Text(
                'notification_settings_level_section'.tr,
                style: AppTextTheme.labelMedium(color: AppColors.textTertiary, fw: FontWeight.w600),
              ),
              SizedBox(height: AppSpacing.md),

              // 긴급 알림 — 항상 ON, 비활성화
              _AlertToggleTile(
                icon: Icons.error_rounded,
                iconColor: const Color(0xFFE53935),
                title: 'notification_settings_urgent'.tr,
                subtitle: 'notification_settings_urgent_desc'.tr,
                value: true,
                enabled: false,
              ),

              // 경고 알림
              _AlertToggleTile(
                icon: Icons.warning_amber_rounded,
                iconColor: const Color(0xFFFF9800),
                title: 'notification_settings_warning'.tr,
                subtitle: 'notification_settings_warning_desc'.tr,
                value: controller.warningEnabled.value,
                onChanged: controller.toggleWarning,
              ),

              // 주의 알림
              _AlertToggleTile(
                icon: Icons.info_rounded,
                iconColor: const Color(0xFFFFC107),
                title: 'notification_settings_caution'.tr,
                subtitle: 'notification_settings_caution_desc'.tr,
                value: controller.cautionEnabled.value,
                onChanged: controller.toggleCaution,
              ),

              // 정보 알림
              _AlertToggleTile(
                icon: Icons.notifications_rounded,
                iconColor: const Color(0xFF4355B9),
                title: 'notification_settings_info'.tr,
                subtitle: 'notification_settings_info_desc'.tr,
                value: controller.infoEnabled.value,
                onChanged: controller.toggleInfo,
              ),

              SizedBox(height: AppSpacing.sp6),

              // 방해금지모드
              Container(
                padding: EdgeInsets.all(AppSpacing.lg),
                decoration: PaperStyle.box(radius: 16.r),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.do_not_disturb_on_rounded,
                          size: 22.w,
                          color: AppColors.onSurfaceVariant,
                        ),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text('notification_settings_dnd'.tr, style: AppTextTheme.bodyLarge(fw: FontWeight.w600)),
                        ),
                        Switch(
                          value: controller.dndEnabled.value,
                          onChanged: controller.toggleDnd,
                          activeThumbColor: const Color(0xFF4355B9),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: Obx(
                            () => HeartbeatScheduleTile(
                              heartbeatTime: controller.dndStartTime,
                              onTap: controller.showDndStartPicker,
                              color: const Color(0xFF4355B9),
                              backgroundColor: const Color(0xFFE8EAF6),
                              label: 'notification_settings_dnd_start'.tr,
                              subLabel: controller.dndStartTime,
                            ),
                          ),
                        ),
                        SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Obx(
                            () => HeartbeatScheduleTile(
                              heartbeatTime: controller.dndEndTime,
                              onTap: controller.showDndEndPicker,
                              color: const Color(0xFF4355B9),
                              backgroundColor: const Color(0xFFE8EAF6),
                              label: 'notification_settings_dnd_end'.tr,
                              subLabel: controller.dndEndTime,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: AppSpacing.sm),
                    Text(
                      'notification_settings_dnd_note'.tr,
                      style: AppTextTheme.bodySmall(color: AppColors.textTertiary),
                    ),
                  ],
                ),
              ),
              SizedBox(height: AppSpacing.sp6),
            ],
          ),
        ),
      ),
      bottomNavigationBar: GuardianBottomNav(currentIndex: (Get.arguments as int?) ?? 2),
    );
  }

}

class _AlertToggleTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  const _AlertToggleTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    this.onChanged,
    this.enabled = true,
  });

  Color get _line => value ? iconColor : PaperStyle.neutralLine;

  /// 끌 수 없는 등급(긴급)은 짙은 검정 바탕으로 따로 세운다(2026-12-12 사용자 요청).
  /// 순수 검정 금지 규칙에 따라 #1A1C1C, 글자는 밝게.
  bool get _locked => !enabled;
  static const _lockedBg = Color(0xFF1A1C1C);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpacing.sm),
      // 종이 디자인(2026-12-12): 대시보드 대상자 카드·알림 카드와 같은 문법 — 등급색 왼쪽 굵은 테두리.
      // 꺼진 등급은 테두리·아이콘을 중립색으로 낮춰 켜짐/꺼짐이 스위치 말고도 한눈에 보이게 한다.
      // (둥근 모서리는 네 변 색이 같아야 그려진다 — 색은 하나로, 굵기만 왼쪽을 키운다.)
      child: Container(
        decoration: BoxDecoration(
          color: _locked ? _lockedBg : null,
          borderRadius: BorderRadius.circular(14.r),
          border: Border(
            left: BorderSide(color: _line, width: 4.w),
            top: BorderSide(color: _line, width: PaperStyle.line),
            right: BorderSide(color: _line, width: PaperStyle.line),
            bottom: BorderSide(color: _line, width: PaperStyle.line),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 좌측: 아이콘 (상하 통합)
              SizedBox(
                width: 56.w,
                child: Center(
                  child: Icon(icon, size: 24.w, color: value ? iconColor : AppColors.textTertiary),
                ),
              ),
              // 우측: 타이틀 + 스위치 / 설명
              Expanded(
                child: Column(
                  children: [
                    // 상단: 타이틀 + 스위치
                    Padding(
                      padding: EdgeInsets.only(
                        left: AppSpacing.md,
                        right: AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(title, style: AppTextTheme.bodyLarge(color: _locked ? Colors.white : null, fw: FontWeight.w600)),
                          ),
                          // 끌 수 없는 등급(긴급)은 흐린 스위치 대신 자물쇠 — 회색 스위치가 "꺼짐"으로
                          // 읽히던 오해를 없앤다. 설명 문구("해제할 수 없습니다")는 그대로 아래에 있다.
                          if (enabled)
                            Switch(
                              value: value,
                              onChanged: onChanged,
                              activeThumbColor: const Color(0xFF4355B9),
                            )
                          else
                            SizedBox(
                              width: 48.w,
                              height: 48.w,
                              child: Icon(Icons.lock_rounded, size: 20.w, color: iconColor),
                            ),
                        ],
                      ),
                    ),
                    // 하단: 설명
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.only(
                        left: AppSpacing.md,
                        right: AppSpacing.md,
                        top: 4.h,
                        bottom: 8.h,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.only(
                          bottomRight: Radius.circular(14.r),
                        ),
                      ),
                      child: Text(subtitle, style: AppTextTheme.bodySmall(color: _locked ? Colors.white70 : AppColors.textTertiary)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
