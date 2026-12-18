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
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_actions.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_base_controller.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_role.dart';
import 'package:anbucheck/app/modules/safety_home/controllers/subject_home_controller.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/activity_permission_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/battery_optimization_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/day_orbit_widgets.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/fit_to_height.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/invite_code_share_card.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/location_permission_warning.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_contact_dialog.dart' show selfCareMethodName;
import 'package:anbucheck/app/modules/safety_home/controllers/guardian_safety_code_controller.dart';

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
      // 이 화면만 밝은 노랑 바탕(2026-12-12) — 다크는 공통 바탕
      backgroundColor: PaperStyle.background,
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
    // 광고는 스크롤 밖 맨 아래에 고정 — 내용 길이·스크롤 위치와 무관하게 항상 보이게(2026-12-12).
    return SafeArea(
      child: Column(
        children: [
          // 내용이 화면 높이를 넘으면 모든 상자를 같은 비율로 줄여 한 화면에 맞춘다(FitToHeight, 2026-12-12).
          // 새로고침(당겨서)은 그대로 되도록 스크롤 뷰 안에 화면 높이만 한 상자를 둔다.
          Expanded(child: LayoutBuilder(builder: (context, box) => RefreshIndicator(
        onRefresh: controller.pullToRefresh,
        color: const Color(0xFF00685E),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
          child: SizedBox(
            height: box.maxHeight,
            child: Align(
              alignment: Alignment.topCenter,
              child: FitToHeight(
          // 남는 높이는 FitGrow 상자(안전 코드·궤도·보고·긴급)가 각자 높이 비율로 나눠 가진다.
          child: FitColumn(
            children: [
              SizedBox(height: AppSpacing.vxs),

              // 헤더 텍스트
              Obx(() {
                Get.find<ThemeService>().isDarkMode.value; // 테마 전환 시 다시 그리기
                return OneLineText(
                  'subject_home_share_title'.tr,
                  // 줄 높이 여백을 없애 글자 아래 간격이 다른 박스 간격과 같게 보이게 한다(2026-12-12)
                  style: AppTextTheme.headlineSmall(color: AppColors.onSurface, fw: FontWeight.w800)
                      .copyWith(height: 1.0),
                );
              }),
              // 박스 사이 간격은 모두 AppSpacing.vmd 하나로 같게 둔다(2026-12-12 사용자 요청) —
              // 경고 박스도 자기 위·아래 여백을 같은 값으로 갖는다.
              SizedBox(height: AppSpacing.vmd),

              // 배터리 사용 제한 해제 권장 (S/G+S 공통, Android 전용)
              // 제한 없음 상태이거나 iOS면 SizedBox.shrink로 공간 미사용
              Obx(() => BatteryOptimizationWarning(
                    needsAction:
                        !Get.find<StabilityService>().batteryUnrestricted.value,
                    onTap: controller.openBatteryOptimizationSettings,
                  )),

              // 안전코드 공유 카드
              // 안전 코드 삭제는 보호자가 겸하는 경우(G+S)만 — 옛 대상자 전용 모드는 서버가 받지 않는다.
              // 버튼 줄은 남는 높이를 나눌 때 세지 않는다(reserve) — 카드가 버튼이 없을 때와 같은 크기로 늘어나고
              // 버튼은 그 안에 들어간다(2026-12-18 사용자 요청).
              Obx(() {
                final onDelete = switch (controller) {
                  GuardianSafetyCodeController c => c.deleteSafetyCode,
                  _ => null,
                };
                final inviteCode = controller.inviteCode;
                return FitGrow(
                  reserve: onDelete != null && inviteCode.isNotEmpty ? InviteCodeShareCard.deleteButtonExtent : 0,
                  child: InviteCodeShareCard(
                    inviteCode: inviteCode,
                    isDark: Get.find<ThemeService>().isDarkMode.value,
                    onCopy: controller.copyInviteCode,
                    onShare: controller.shareInviteCode,
                    onDelete: onDelete,
                  ),
                );
              }),

              // 활동 권한 거부 경고 (양쪽 공통 — S 누락 위젯이 통합으로 자동 적용)
              Obx(() => ActivityPermissionWarning(
                    denied: controller.activityPermissionDenied.value,
                    onTap: controller.requestActivityPermissionAgain,
                  )),
              SizedBox(height: AppSpacing.vmd),

              // 시계(보고 전 = 예약 시각, 보고 후 = 보고된 시각) + 상태 + 시각 변경(항상 활성)을 한 카드에.
              // 알림 탭 강조(테두리 깜빡임·흔들림)는 없앴다(2026-12-12 사용자 결정 — 이 화면 애니메이션은 시계 바늘 하나).
              FitGrow(child: Obx(() => DayOrbitCard(
                    state: controller.checkCardState,
                    title: controller.checkCardTitle,
                    body: controller.checkCardBody,
                    hour: controller.clockTime.hour,
                    minute: controller.clockTime.minute,
                    heartbeatTime: controller.heartbeatTime.value,
                    onScheduleTap: controller.showTimePickerDialog,
                  ))),
              SizedBox(height: AppSpacing.vmd),

              // 안전 보고 — 받을 보호자가 있거나 나를 위한 안부를 쓸 때만 활성
              FitGrow(child: Obx(() {
                final actions = controller.actions;
                return PulseActionButton(
                  isReporting: controller.isReporting.value,
                  enabled: actions.canReport,
                  description: actions.selfOnly ? 'self_care_report_desc'.tr : null,
                  onPressed: controller.reportNow,
                );
              })),

              // 긴급 도움 요청 — 받을 보호자가 없으면 [저장된 메시지 보내기]로 바뀌거나 꺼진다
              FitGrow(child: Obx(() {
                final actions = controller.actions;
                return switch (actions.help) {
                  SafetyHelpButton.message => Padding(
                      padding: EdgeInsets.only(top: AppSpacing.vmd),
                      child: MessageActionButton(
                        enabled: actions.canHelp,
                        onPressed: controller.selfCare.askAndSendMessage,
                      ),
                    ),
                  SafetyHelpButton.emergency => Padding(
                      padding: EdgeInsets.only(top: AppSpacing.vmd),
                      child: SosActionButton(
                        isSending: controller.isSendingEmergency.value,
                        enabled: actions.canHelp,
                        onPressed: () => _showEmergencyConfirm(),
                      ),
                    ),
                };
              })),

              // 위치 권한 경고 (양쪽 공통)
              Obx(() => LocationPermissionWarning(
                    denied: controller.locationPermissionDenied.value,
                    onTap: controller.requestLocationPermissionAgain,
                  )),
              SizedBox(height: AppSpacing.vsm),
            ],
          ),
              ),
            ),
          ),
        ),
      ))),
          Padding(
            padding: EdgeInsets.fromLTRB(
                AppSpacing.horizontalMargin, AppSpacing.vxs, AppSpacing.horizontalMargin, AppSpacing.vxs),
            child: const BannerAdWidget(),
          ),
        ],
      ),
    );
  }

  // ── 다이얼로그 (공통) ──────────────────────────────────────────────

  void _showEmergencyConfirm() {
    // 컨트롤러 소유를 StatefulWidget에 위임한다. State.dispose는 위젯이 트리에서
    // 완전히 제거된 뒤(닫힘 애니메이션 종료 후)에만 호출되므로 "used after disposed"가
    // 발생하지 않는다. (핸들러/Future 완료 시점 dispose는 애니메이션 프레임과 race라 실패)
    AppDialog.show(
      _EmergencyConfirmDialog(
        guardians: controller.receivingGuardians,
        contacts: controller.canAlsoNotifyContact
            ? (controller.selfCare.entity.value?.contacts.where((c) => !c.isRefused).toList() ?? const [])
            : const [],
        onSend: (message, {required toGuardians, required toContact}) => controller.sendEmergency(
          message: message,
          toGuardians: toGuardians,
          toContact: toContact,
        ),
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
  final int guardians;

  /// 나를 위한 안부도 쓰는 사람 — 보호자와 연락받을 분 중 누구에게 보낼지 고른다.
  /// 비어 있으면 고르지 않고 보호자에게만 보낸다.
  final List<SelfCareContact> contacts;
  final void Function(String message, {required bool toGuardians, required bool toContact}) onSend;

  const _EmergencyConfirmDialog({
    required this.guardians,
    required this.contacts,
    required this.onSend,
  });

  @override
  State<_EmergencyConfirmDialog> createState() =>
      _EmergencyConfirmDialogState();
}

class _EmergencyConfirmDialogState extends State<_EmergencyConfirmDialog> {
  final _msgController = TextEditingController();

  // 연락받을 분은 처음에는 꺼 둔다 — 급할 때 먼저 움직일 수 있는 쪽은 보호자다.
  bool _toGuardians = true;
  bool _toContact = false;

  bool get _canSend => _toGuardians || _toContact;
  bool get _canChooseContact => widget.contacts.isNotEmpty;

  /// 고른 방법에 맞춘 설명 — 이메일뿐이면 "메일로 전달"
  String get _contactHow {
    final methods = {for (final c in widget.contacts) c.method};
    if (methods.length == 1 && methods.contains(SelfCareMethod.email)) return 'self_care_sos_by_mail'.tr;
    return 'self_care_sos_by_methods'.trParams({
      'methods': [for (final m in SelfCareMethod.values) if (methods.contains(m)) selfCareMethodName(m)].join('·'),
    });
  }

  @override
  void dispose() {
    _msgController.dispose();
    super.dispose();
  }

  Widget _receiver(String title, String how, bool checked, VoidCallback onTap) => Padding(
        padding: EdgeInsets.only(top: 8.h),
        child: SelfCareCheckRow(
          checked: checked,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextTheme.bodyMedium(color: GlassColors.title, fw: FontWeight.w700)),
              Text(how, style: AppTextTheme.bodySmall(color: GlassColors.body)),
            ],
          ),
        ),
      );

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
              _canChooseContact
                  ? 'self_care_sos_who'.tr
                  : 'subject_home_emergency_confirm_body'.tr,
              style: AppTextTheme.bodyMedium(color: GlassColors.body),
            ),
            if (_canChooseContact) ...[
              _receiver(
                NumberText.tr('self_care_sos_guardians', 'count', widget.guardians),
                'self_care_sos_by_push'.tr,
                _toGuardians,
                () => setState(() => _toGuardians = !_toGuardians),
              ),
              _receiver(
                'self_care_contact'.tr,
                _contactHow,
                _toContact,
                () => setState(() => _toContact = !_toContact),
              ),
            ],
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
          onPressed: !_canSend
              ? null
              : () {
                  final message = _msgController.text;
                  Get.back();
                  widget.onSend(message, toGuardians: _toGuardians, toContact: _toContact);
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
