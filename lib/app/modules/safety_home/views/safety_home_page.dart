import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:anbucheck/app/core/services/stability_service.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/utils/back_press_handler.dart';
import 'package:anbucheck/app/core/utils/constants.dart';
import 'package:anbucheck/app/core/widgets/banner_ad_widget.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_base_controller.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/subject_home_controller.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/activity_permission_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/battery_optimization_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/check_state_card.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/emergency_button.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/invite_code_share_card.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/location_permission_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/manual_report_button.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/schedule_row_button.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';

/// 안전 홈 페이지 — S 모드와 G+S 모드 통합 페이지
///
/// `controller.role`에 따라 AppBar/Drawer/PopScope/일부 enabled 조건만 분기.
/// 본문 위젯 구성은 양쪽 100% 공통이며, 활동 권한 경고 위젯이 양쪽 모두 적용된다.
class SafetyHomePage extends GetView<SafetyHomeBaseController> {
  const SafetyHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final isSubject = controller.role == HomeRole.subject;

    // S 전용 초기화: 앱 버전 로드 (Drawer 표시용)
    if (isSubject) {
      (controller as SubjectHomeController).loadAppVersion();
    }

    final scaffoldKey = GlobalKey<ScaffoldState>();

    final scaffold = Scaffold(
      key: isSubject ? scaffoldKey : null,
      backgroundColor: AppColors.surface,
      drawer: isSubject ? _buildDrawer(scaffoldKey) : null,
      appBar: _buildAppBar(scaffoldKey, isSubject),
      body: _buildBody(isSubject),
    );

    // S 모드만 PopScope + BackPressHandler 적용
    if (isSubject) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) BackPressHandler.onBackPressed();
        },
        child: scaffold,
      );
    }
    return scaffold;
  }

  // ── AppBar ─────────────────────────────────────────────────────────

  AppBar _buildAppBar(GlobalKey<ScaffoldState> scaffoldKey, bool isSubject) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: isSubject
          ? IconButton(
              icon: Icon(Icons.menu, color: AppColors.onSurface, size: 24.w),
              onPressed: () => scaffoldKey.currentState?.openDrawer(),
            )
          : IconButton(
              icon: Icon(Icons.arrow_back_ios_rounded,
                  color: AppColors.onSurface, size: 20.w),
              onPressed: () => Get.back(),
            ),
      title: Text(
        isSubject ? 'app_name'.tr : 'gs_safety_code_title'.tr,
        style: AppTextTheme.headlineSmall(),
      ),
      actions: [
        Obx(() {
          // 연결된 보호자가 1명 이상이면 표시 — S/G+S 공통, 구독 상태와 무관.
          // (안전코드 페이지=대상자 기능은 구독 만료에 영향받지 않아야 한다)
          final visible = controller.guardianCount.value > 0;
          if (!visible) return const SizedBox.shrink();
          return _buildGuardianBadge(isSubject);
        }),
      ],
    );
  }

  Widget _buildGuardianBadge(bool isSubject) {
    final count = controller.guardianCount.value;
    void onTap() => AppSnackbar.message(
          'subject_home_guardian_count'.trParams({'count': '$count'}),
          position: isSubject ? SnackPosition.BOTTOM : SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );

    if (isSubject) {
      // S 디자인: CircleAvatar
      return GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.only(right: 16.w),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 18.r,
                backgroundColor: const Color(0xFFE0F2F1),
                child: Icon(Icons.person,
                    size: 20.w, color: const Color(0xFF00685E)),
              ),
              SizedBox(width: 4.w),
              Text(
                'x$count',
                style: AppTextTheme.labelMedium(
                  color: const Color(0xFF00685E),
                  fw: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // G+S 디자인: Material InkWell pill
    return Padding(
      padding: EdgeInsets.only(right: 16.w),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20.r),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2F1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person,
                    size: 20.w, color: const Color(0xFF00685E)),
                SizedBox(width: 4.w),
                Text(
                  'x$count',
                  style: AppTextTheme.labelMedium(
                    color: const Color(0xFF00685E),
                    fw: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Body ──────────────────────────────────────────────────────────

  Widget _buildBody(bool isSubject) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: controller.pullToRefresh,
        color: const Color(0xFF00685E),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: AppSpacing.vxs),

              // 헤더 텍스트
              Obx(() => Text(
                    'subject_home_share_title'.tr,
                    style: AppTextTheme.headlineMedium(
                      color: Get.find<ThemeService>().isDarkMode.value
                          ? const Color(0xFF80CBC4)
                          : const Color(0xFF00685E),
                    ),
                  )),
              SizedBox(height: AppSpacing.vsm),

              // 배터리 사용 제한 해제 권장 (S/G+S 공통, Android 전용)
              // 제한 없음 상태이거나 iOS면 SizedBox.shrink로 공간 미사용
              Obx(() => BatteryOptimizationWarning(
                    needsAction:
                        !Get.find<StabilityService>().batteryUnrestricted.value,
                    onTap: controller.openBatteryOptimizationSettings,
                  )),

              // 안전코드 공유 카드
              Obx(() => InviteCodeShareCard(
                    inviteCode: controller.inviteCode,
                    isDark: Get.find<ThemeService>().isDarkMode.value,
                    onCopy: controller.copyInviteCode,
                    onShare: controller.shareInviteCode,
                  )),

              // 활동 권한 거부 경고 (양쪽 공통 — S 누락 위젯이 통합으로 자동 적용)
              Obx(() => ActivityPermissionWarning(
                    denied: controller.activityPermissionDenied.value,
                    onTap: controller.requestActivityPermissionAgain,
                  )),
              SizedBox(height: AppSpacing.vlg),

              // 안부 확인 상태 카드
              Obx(() => CheckStateCard(
                    state: controller.checkCardState,
                    title: controller.checkCardTitle,
                    body: controller.checkCardBody,
                    isDark: Get.find<ThemeService>().isDarkMode.value,
                  )),
              SizedBox(height: AppSpacing.vlg),

              // 안부 확인 시각 변경 — **항상 활성**(보고/긴급과 달리 게이팅하지 않는다).
              // 이건 누군가에게 무엇을 보내는 동작이 아니라 설정이라, 보호자가 0명이어도
              // 오해를 만들 여지가 없다. 게다가 이 스케줄은 보호자 유무와 무관하게 이미
              // 동작 중이다(WorkManager 발화 → heartbeat 전송 → 걸음수 이력 적재) —
              // 이미 적용 중인 값을 못 바꾸게 막는 게 오히려 앞뒤가 안 맞는다.
              // ⚠️ 되돌리지 말 것: 막아두면 "연결부터 하고 설정은 나중에"를 강제하게 되고,
              // 야간 노동자가 기본값 18:00인 채로 보호자를 연결하면 그 시각엔 자고 있어
              // steps=0 + 화면 꺼짐 → suspicious=true → **보호자의 첫 알림이 거짓 경고**가 된다.
              Obx(
                () => ScheduleRowButton(
                  heartbeatTime: controller.heartbeatTime.value,
                  enabled: true,
                  isDark: Get.find<ThemeService>().isDarkMode.value,
                  onTap: controller.showTimePickerDialog,
                ),
              ),
              SizedBox(height: AppSpacing.vlg),

              // 안전 보고 버튼 — 연결된 보호자가 있을 때만 활성 (구독 무관)
              Obx(() => ManualReportButton(
                    isReporting: controller.isReporting.value,
                    enabled: _isReportEnabled,
                    isDark: Get.find<ThemeService>().isDarkMode.value,
                    onPressed: controller.reportNow,
                  )),
              SizedBox(height: AppSpacing.vlg),

              // 긴급 도움 요청 버튼 — enabled 조건 동일
              Obx(() => EmergencyButton(
                    isSending: controller.isSendingEmergency.value,
                    enabled: _isReportEnabled,
                    onPressed: () => _showEmergencyConfirm(),
                  )),

              // 위치 권한 경고 (양쪽 공통)
              Obx(() => LocationPermissionWarning(
                    denied: controller.locationPermissionDenied.value,
                    onTap: controller.requestLocationPermissionAgain,
                  )),
              SizedBox(height: AppSpacing.vlg),

              const BannerAdWidget(),
              SizedBox(height: AppSpacing.vlg),
            ],
          ),
        ),
      ),
    );
  }

  /// **보고/긴급** 활성화 조건 — S/G+S 공통: 연결된 보호자가 1명 이상일 때만.
  /// 구독 만료와 무관(연결만 있으면 동작). 연결된 보호자가 없을 때만 비활성.
  /// 화면 자체와 새로고침(pull-to-refresh)은 이 조건과 무관하게 항상 동작한다.
  ///
  /// 두 버튼을 막는 이유는 **거짓 안심 차단**이다 — 받을 보호자가 없는데 긴급 요청이
  /// 나갔다고 믿게 하거나 "보호자에게 전했습니다"라고 안내하면 안 된다.
  /// ⚠️ **시각 변경은 여기에 포함되지 않는다**(항상 활성) — 전달 동작이 아니라 설정이라
  /// 같은 위험이 없다. 세 버튼을 다시 하나로 묶지 말 것.
  bool get _isReportEnabled => controller.guardianCount.value > 0;

  // ── 다이얼로그 (공통) ──────────────────────────────────────────────

  void _showEmergencyConfirm() {
    // 컨트롤러 소유를 StatefulWidget에 위임한다. State.dispose는 위젯이 트리에서
    // 완전히 제거된 뒤(닫힘 애니메이션 종료 후)에만 호출되므로 "used after disposed"가
    // 발생하지 않는다. (핸들러/Future 완료 시점 dispose는 애니메이션 프레임과 race라 실패)
    AppDialog.show(
      _EmergencyConfirmDialog(
        onSend: (message) => controller.sendEmergency(message: message),
      ),
    );
  }

  // ── Drawer (S 전용) ───────────────────────────────────────────────

  Widget _buildDrawer(GlobalKey<ScaffoldState> scaffoldKey) {
    final s = controller as SubjectHomeController;
    final screenHeight = MediaQuery.of(Get.context!).size.height;

    return Drawer(
      backgroundColor: AppColors.surface.withValues(alpha: 0.92),
      child: Row(
        children: [
          Expanded(
            child: SafeArea(
              child: Column(
                children: [
                  // 헤더 영역 (화면 1/3)
                  Container(
                    height: screenHeight / 3,
                    width: double.infinity,
                    color: Get.find<ThemeService>().isDarkMode.value
                        ? AppColors.surface
                        : const Color(0xFFB2DFDB),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 4.h,
                          right: 4.w,
                          child: GestureDetector(
                            onTap: () =>
                                scaffoldKey.currentState?.closeDrawer(),
                            child: Padding(
                              padding: EdgeInsets.all(12.w),
                              child: Icon(Icons.close_rounded,
                                  size: 28.w,
                                  color: AppColors.onSurfaceVariant),
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 48.r,
                                backgroundColor:
                                    Get.find<ThemeService>().isDarkMode.value
                                        ? const Color(0xFF00695C)
                                        : const Color(0xFF80CBC4),
                                child: Icon(Icons.person,
                                    size: 56.w, color: Colors.white),
                              ),
                              SizedBox(height: AppSpacing.md),
                              Obx(() => Text(
                                    s.inviteCode.isNotEmpty
                                        ? s.inviteCode
                                        : '---  ----',
                                    style: TextStyle(
                                      fontSize: 28.sp,
                                      fontWeight: FontWeight.w800,
                                      color: s.inviteCode.isNotEmpty
                                          ? (Get.find<ThemeService>()
                                                  .isDarkMode
                                                  .value
                                              ? Colors.white
                                              : const Color(0xFF00685E))
                                          : AppColors.textTertiary,
                                      letterSpacing: 1.5,
                                    ),
                                  )),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(color: AppColors.surfaceContainerHigh, height: 1),

                  // 스크롤 가능한 메뉴 영역 (큰 글씨 접근성 대응)
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 다크모드 전환
                          Obx(() {
                            final themeSvc = Get.find<ThemeService>();
                            final isDark = themeSvc.isDarkMode.value;
                            return ListTile(
                              leading: Icon(
                                isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                size: 22.w,
                                color: AppColors.onSurfaceVariant,
                              ),
                              title: Text(
                                isDark
                                    ? 'drawer_light_mode'.tr
                                    : 'drawer_dark_mode'.tr,
                                style: AppTextTheme.bodyLarge(),
                              ),
                              onTap: () {
                                scaffoldKey.currentState?.closeDrawer();
                                Future.delayed(
                                    const Duration(milliseconds: 300),
                                    themeSvc.toggle);
                              },
                            );
                          }),

                          Divider(
                              color: AppColors.surfaceContainerHigh, height: 1),

                          // S → G+S 전환
                          ListTile(
                            leading: Icon(Icons.family_restroom_rounded,
                                size: 22.w, color: const Color(0xFF4355B9)),
                            title: Text('drawer_enable_guardian'.tr,
                                style: AppTextTheme.bodyLarge(
                                    color: const Color(0xFF4355B9))),
                            onTap: () {
                              scaffoldKey.currentState?.closeDrawer();
                              Future.delayed(const Duration(milliseconds: 300),
                                  () => _showSwitchToGuardianConfirm(s));
                            },
                          ),

                          Divider(
                              color: AppColors.surfaceContainerHigh, height: 1),

                          // 법적 문서
                          ListTile(
                            leading: Icon(Icons.description_outlined,
                                size: 22.w,
                                color: AppColors.onSurfaceVariant),
                            title: Text('drawer_privacy_policy'.tr,
                                style: AppTextTheme.bodyLarge()),
                            trailing: Icon(Icons.open_in_new_rounded,
                                size: 18.w,
                                color: AppColors.onSurfaceVariant),
                            onTap: () => launchUrl(
                                Uri.parse(AppConstants.privacyPolicyUrl),
                                mode: LaunchMode.externalApplication),
                          ),
                          ListTile(
                            leading: Icon(Icons.gavel_rounded,
                                size: 22.w,
                                color: AppColors.onSurfaceVariant),
                            title: Text('drawer_terms'.tr,
                                style: AppTextTheme.bodyLarge()),
                            trailing: Icon(Icons.open_in_new_rounded,
                                size: 18.w,
                                color: AppColors.onSurfaceVariant),
                            onTap: () => launchUrl(
                                Uri.parse(AppConstants.termsOfServiceUrl),
                                mode: LaunchMode.externalApplication),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const Divider(height: 1),

                  // 탈퇴
                  ListTile(
                    leading: Icon(Icons.logout_rounded,
                        color: Colors.redAccent, size: 22.w),
                    title: Text('drawer_withdraw'.tr,
                        style:
                            AppTextTheme.bodyLarge(color: Colors.redAccent)),
                    onTap: () => _showDeleteConfirm(scaffoldKey, s),
                  ),

                  // 앱 버전
                  Padding(
                    padding: EdgeInsets.only(
                        bottom: AppSpacing.lg,
                        top: AppSpacing.sm,
                        right: AppSpacing.horizontalMargin),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Obx(() => Text(
                            'v${s.appVersion.value}',
                            style: AppTextTheme.bodySmall(
                                color: AppColors.textTertiary),
                          )),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 1,
            color: Colors.white,
          ),
        ],
      ),
    );
  }

  // ── Drawer 내부 다이얼로그 (S 전용) ────────────────────────────────

  void _showSwitchToGuardianConfirm(SubjectHomeController s) {
    AppDialog.show(
      GlassAlertDialog(
        icon: Icons.group_add_rounded,
        title: Row(
          children: [
            Expanded(
              child: Text('s_to_gs_dialog_title'.tr,
                  style: AppTextTheme.headlineSmall(
                      fw: FontWeight.w700,
                      color: GlassColors.title)),
            ),
            GestureDetector(
              onTap: () => Get.back(),
              child: Padding(
                padding: EdgeInsets.all(4.w),
                child: Icon(Icons.close_rounded,
                    size: 24.w, color: GlassColors.body),
              ),
            ),
          ],
        ),
        content: Text('s_to_gs_dialog_body'.tr,
            style: AppTextTheme.bodyMedium(color: GlassColors.body)),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
              s.switchToGuardian();
            },
            child: Text('s_to_gs_dialog_confirm'.tr,
                style: AppTextTheme.bodyMedium(
                    color: const Color(0xFF4355B9))),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(
      GlobalKey<ScaffoldState> scaffoldKey, SubjectHomeController s) {
    scaffoldKey.currentState?.closeDrawer();
    AppDialog.show(
      GlassAlertDialog(
        title: Text('drawer_withdraw'.tr,
            style: AppTextTheme.headlineSmall(
                fw: FontWeight.w700, color: GlassColors.title)),
        content: Text('drawer_withdraw_message'.tr,
            style: AppTextTheme.bodyMedium(color: GlassColors.body)),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('common_cancel'.tr,
                style:
                    AppTextTheme.bodyMedium(color: GlassColors.body)),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              s.deleteAccount();
            },
            child: Text('drawer_withdraw'.tr,
                style: AppTextTheme.bodyMedium(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

/// 긴급 도움 요청 확인 다이얼로그.
///
/// `TextEditingController`를 State가 소유하여 위젯이 트리에서 제거된 뒤
/// (닫힘 애니메이션 종료 후) `dispose`되도록 한다 — 핸들러/Future 완료 시점의
/// 즉시 dispose는 닫힘 애니메이션 프레임과 race라 "used after disposed"가 발생한다.
class _EmergencyConfirmDialog extends StatefulWidget {
  final void Function(String message) onSend;

  const _EmergencyConfirmDialog({required this.onSend});

  @override
  State<_EmergencyConfirmDialog> createState() =>
      _EmergencyConfirmDialogState();
}

class _EmergencyConfirmDialogState extends State<_EmergencyConfirmDialog> {
  final _msgController = TextEditingController();

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassAlertDialog(
      icon: Icons.sos_rounded,
      title: Text(
        'subject_home_emergency_confirm_title'.tr,
        style: AppTextTheme.headlineSmall(
          fw: FontWeight.w700,
          color: const Color(0xFFB71C1C),
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'subject_home_emergency_confirm_body'.tr,
              style: AppTextTheme.bodyMedium(color: GlassColors.body),
            ),
            SizedBox(height: AppSpacing.vmd),
            TextField(
              controller: _msgController,
              maxLength: 100,
              maxLines: 3,
              minLines: 1,
              textInputAction: TextInputAction.newline,
              style: AppTextTheme.bodyMedium(),
              decoration: InputDecoration(
                hintText: 'emergency_message_hint'.tr,
                hintStyle:
                    AppTextTheme.bodyMedium(color: const Color(0xFF6F7978)),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(),
          child: Text(
            'common_cancel'.tr,
            style: AppTextTheme.bodyMedium(color: GlassColors.body),
          ),
        ),
        TextButton(
          onPressed: () {
            final message = _msgController.text;
            Get.back();
            widget.onSend(message);
          },
          child: Text(
            'subject_home_emergency_confirm_send'.tr,
            style: AppTextTheme.bodyMedium(
              color: const Color(0xFFB71C1C),
              fw: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
