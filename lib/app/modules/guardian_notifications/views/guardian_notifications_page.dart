import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/widgets/resume_replay_mixin.dart';
import 'package:anbucheck/app/core/utils/duo_right_inset.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/modules/guardian_notifications/controllers/guardian_notifications_controller.dart';
import 'package:anbucheck/app/core/utils/back_press_handler.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/routes/app_pages.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart' show todayActivityLabel;
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';

/// 보호자 알림 목록 페이지 — 당일 알림만 표시 (서버 API 기반)
class GuardianNotificationsPage
    extends GetWidget<GuardianNotificationsController> {
  const GuardianNotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) BackPressHandler.onBackPressed();
      },
      child: Scaffold(
      backgroundColor: GuardianPalette.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Icon(Icons.notifications_rounded, size: 22.w, color: AppColors.onSurface),
            SizedBox(width: 8.w),
            Flexible(child: Text('notifications_title'.tr, style: AppTextTheme.headlineSmall(), overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          // 전체 삭제 — 지울 알림이 있을 때만 노출한다.
          // 숨길 때도 Visibility(maintainSize)로 자리를 남겨, 알림이 들어오거나
          // 전부 지워질 때 우측 새로고침 아이콘이 좌우로 튀지 않게 한다.
          Obx(() => Visibility(
            visible: controller.visibleNotifications.isNotEmpty,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: IconButton(
              icon: Icon(Icons.delete_outline_rounded,
                  size: 24.w,
                  color: controller.isLoading
                      ? const Color(0xFFE53935).withValues(alpha: 0.4)
                      : const Color(0xFFE53935)),
              onPressed:
                  controller.isLoading ? null : () => _confirmDeleteAll(context),
            ),
          )),
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.horizontalMargin - 12.w),
            child: Obx(() => IconButton(
              icon: Icon(Icons.refresh_rounded,
                  color: controller.isLoading
                      ? GuardianPalette.accent.withValues(alpha: 0.4)
                      : GuardianPalette.accent,
                  size: 24.w),
              onPressed: controller.isLoading ? null : controller.load,
            )),
          ),
        ],
      ),
      body: Obx(() {
        // 구독 만료 시에는 로드가 컨트롤러에서 차단되어(통신 차단) 목록이 비고,
        // 아래 빈 상태(_EmptyState)가 표시된다.
        final items = controller.visibleNotifications;
        final privateSteps = GuardianNotificationsController.privateStepsCodes;

        // 헤더("오늘 받은 알림" + 자정 삭제 안내 + 등급 안내 [?])는 알림 유무와
        // 무관하게 항상 표시한다 — 알림이 없을 때도 "왜 비어 있는지"(자정 자동 삭제)와
        // 등급 안내 진입점이 사라지지 않아야 한다.
        // iPhone Duo 전용 오른쪽 여백(공통 함수) — [?]가 시스템 영역에 가려지지 않게 한다.
        final duoInset = duoRightInset(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              // 우측 마진을 IconButton 내부 여백(12)만큼 당겨, 48dp 터치 영역을 주면서도
              // 아이콘이 좌측 텍스트와 같은 수평 마진에 맞춰 보이도록 한다(AppBar 액션과 동일 패턴).
              padding: EdgeInsets.only(
                left: AppSpacing.horizontalMargin,
                right: AppSpacing.horizontalMargin - 12.w + duoInset,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    // 종이 디자인: 대시보드 「보호 대상자 리스트」와 같은 굵은 소제목.
                    child: Text('notifications_today'.tr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextTheme.bodyLarge(fw: FontWeight.w800)),
                  ),
                  IconButton(
                    icon: Icon(Icons.help_outline_rounded,
                        size: 24.w,
                        color: AppColors.textTertiary),
                    onPressed: () => _showAlertLevelGuide(context),
                    // 디자인 시스템 최소 터치 영역 48×48dp 확보
                    constraints: BoxConstraints(minWidth: 48.w, minHeight: 48.w),
                    padding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
              child: Text(
                'notifications_auto_delete_notice'.tr,
                style: AppTextTheme.bodySmall(
                  color: const Color(0xFFE53935).withValues(alpha: 0.7),
                ).copyWith(fontSize: 11.sp),
              ),
            ),
            SizedBox(height: AppSpacing.md),
            Expanded(
              child: items.isEmpty && !controller.isLoading
                  ? const _EmptyState()
                  : Stack(
                      children: [
                        SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                              horizontal: AppSpacing.horizontalMargin),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < items.length; i++)
                                _ZigZagEntrance(
                                  index: i,
                                  child: _NotificationCard(
                                    item: items[i],
                                    activityOnly: items[i].messageKey == 'steps' &&
                                        privateSteps.contains(items[i].inviteCode),
                                  ),
                                ),
                              SizedBox(height: AppSpacing.sp6),
                            ],
                          ),
                        ),
                        if (controller.isLoading)
                          Container(
                            color: Colors.black.withValues(alpha: 0.1),
                            child: const Center(
                              child: CircularProgressIndicator(color: Color(0xFF4355B9)),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      }),
      bottomNavigationBar: const GuardianBottomNav(currentIndex: 2),
    ),
    );
  }

  void _confirmDeleteAll(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (dialogContext) => GlassBackdrop(child: GlassAlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text('notifications_delete_all_title'.tr, style: AppTextTheme.headlineSmall(color: GlassColors.title)),
        content: Text('notifications_delete_all_message'.tr, style: AppTextTheme.bodyMedium(color: GlassColors.body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('common_cancel'.tr, style: AppTextTheme.bodyLarge(color: GlassColors.muted)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              controller.deleteAll();
            },
            child: Text('common_delete'.tr, style: AppTextTheme.bodyLarge(color: const Color(0xFFE53935), fw: FontWeight.w600)),
          ),
        ],
      ),
      ),
    );
  }

  void _showAlertLevelGuide(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (dialogContext) => GlassBackdrop(child: GlassAlertDialog(
        icon: Icons.notifications_active_rounded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text('notifications_guide_title'.tr, style: AppTextTheme.headlineSmall(color: GlassColors.title)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _alertGuideItem(
                icon: Icons.check_circle_rounded,
                color: const Color(0xFF4CAF50),
                title: 'notifications_level_health'.tr,
                description: 'notifications_level_health_desc'.tr,
              ),
              SizedBox(height: AppSpacing.lg),
              _alertGuideItem(
                icon: Icons.info_rounded,
                color: const Color(0xFFFFC107),
                title: 'notifications_level_caution'.tr,
                description: 'notifications_level_caution_desc'.tr,
              ),
              SizedBox(height: AppSpacing.lg),
              _alertGuideItem(
                icon: Icons.warning_amber_rounded,
                color: const Color(0xFFFF9800),
                title: 'notifications_level_warning'.tr,
                description: 'notifications_level_warning_desc'.tr,
              ),
              SizedBox(height: AppSpacing.lg),
              _alertGuideItem(
                icon: Icons.error_rounded,
                color: const Color(0xFFE53935),
                title: 'notifications_level_urgent'.tr,
                description: 'notifications_level_urgent_desc'.tr,
              ),
              SizedBox(height: AppSpacing.lg),
              Divider(color: GlassColors.divider),
              SizedBox(height: AppSpacing.md),
              _alertGuideItem(
                icon: Icons.notifications_rounded,
                color: const Color(0xFF4355B9),
                title: 'notifications_level_info'.tr,
                description: 'notifications_level_info_desc'.tr,
              ),
              SizedBox(height: AppSpacing.md),
              Text(
                'notifications_activity_note'.tr,
                style: AppTextTheme.bodySmall(color: GlassColors.muted).copyWith(fontSize: 11.sp),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('common_confirm'.tr, style: AppTextTheme.bodyLarge(color: const Color(0xFF4355B9), fw: FontWeight.w600)),
          ),
        ],
      ),
      ),
    );
  }

  Widget _alertGuideItem({
    required IconData icon,
    required Color color,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22.w, color: color),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextTheme.bodyLarge(fw: FontWeight.w600, color: GlassColors.title)),
              SizedBox(height: 2.h),
              Text(description, style: AppTextTheme.bodySmall(color: GlassColors.body)),
            ],
          ),
        ),
      ],
    );
  }

}

// ─── 알림 카드 ─────────────────────────────────────────────────────────────────

/// 목록 진입 연출 — 카드가 좌·우에서 번갈아(지그재그) 슬라이드+페이드로 들어온다.
///
/// 짝수 번째는 왼쪽, 홀수 번째는 오른쪽에서 시작하고 위에서부터 시차를 둔다.
/// 위치(index) 기준 State라 목록이 갱신(새로고침)돼도 이미 보이던 자리의 카드는
/// 다시 재생되지 않고, 새로 생긴 자리만 재생된다. 화면 밖 카드의 시차가 길어지지
/// 않도록 index를 [_maxStaggerIndex]로 제한한다.
class _ZigZagEntrance extends StatefulWidget {
  final int index;
  final Widget child;

  const _ZigZagEntrance({required this.index, required this.child});

  @override
  State<_ZigZagEntrance> createState() => _ZigZagEntranceState();
}

class _ZigZagEntranceState extends State<_ZigZagEntrance>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver, ResumeReplayMixin {
  static const int _maxStaggerIndex = 8;
  static const Duration _stagger = Duration(milliseconds: 90);

  late final AnimationController _ctrl;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
    _curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _play();
  }

  Timer? _timer;

  /// 처음부터 재생 — 위에서부터 시차를 두고 시작한다.
  void _play() {
    _timer?.cancel();
    _ctrl.value = 0;
    final i = widget.index > _maxStaggerIndex ? _maxStaggerIndex : widget.index;
    _timer = Timer(_stagger * i, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void replayOnResume() => _play();

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 짝수: 왼쪽(-), 홀수: 오른쪽(+). RTL(아랍어)에서도 화면 기준 좌·우를 유지하려고
    // 방향에 따라 부호를 맞춘다.
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final fromLeft = widget.index.isEven != isRtl;
    final slide = Tween<Offset>(
      begin: Offset(fromLeft ? -0.35 : 0.35, 0),
      end: Offset.zero,
    ).animate(_curve);
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(position: slide, child: widget.child),
    );
  }
}


class _NotificationCard extends StatelessWidget {
  final NotificationEntity item;

  /// 걸음수 비공개 대상자의 '정보' 카드 — 걸음수 대신 "오늘 활동량 : 등급"으로 그린다.
  final bool activityOnly;

  const _NotificationCard({required this.item, this.activityOnly = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        width: double.infinity,
        // 1단(아이콘 행)은 36 아이콘 배지가 높이를 잡아 이미 두툼하므로 위쪽 여백만
        // 한 단계 줄인다(lg 16 → md 12). 좌우·아래는 본문 기준이라 lg 유지.
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.md,
          bottom: AppSpacing.lg,
        ),
        // 종이 디자인(2026-12-12): 정상·정보는 채움 없이 등급색 얇은 테두리만.
        // 주의·경고·긴급은 대시보드 대상자 카드와 같은 문법 — 옅은 등급 바탕 + 왼쪽만 굵은 테두리로
        // 목록을 훑을 때 눈이 먼저 멈추게 한다.
        decoration: _isAlert
            ? BoxDecoration(
                color: _alertBackground,
                borderRadius: BorderRadius.circular(16.r),
                border: Border(
                  left: BorderSide(color: _iconColor, width: 4.w),
                  top: BorderSide(color: _iconColor, width: PaperStyle.lineStrong),
                  right: BorderSide(color: _iconColor, width: PaperStyle.lineStrong),
                  bottom: BorderSide(color: _iconColor, width: PaperStyle.lineStrong),
                ),
              )
            : PaperStyle.box(line: _iconColor, radius: 16.r),
        // 2단 구조 — 1단: 아이콘 · 등급 라벨 · 시각(같은 라인, 상하 중앙 정렬)
        //            2단: 알림 본문(카드 좌우 패딩에 그대로 맞춰 전체 폭 사용)
        //
        // 이전에는 아이콘이 좌측에 서고 라벨·시각·본문이 그 오른쪽 열에 들어가서,
        // (a) 아이콘이 카드 상단에 붙어 보이고 (b) 본문의 좌측 시작점이 아이콘 폭만큼
        // 밀려 카드 좌측 패딩과 어긋나 보였다. 등급별로 다른 건 색·아이콘·라벨뿐이므로
        // 이 구조는 모든 알림 카드(정상/정보/주의/경고/긴급)에 동일하게 적용된다.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36.w,
                  height: 36.w,
                  decoration: BoxDecoration(
                    color: PaperStyle.iconTint(_iconColor),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(_icon, size: 20.w, color: _iconColor),
                ),
                SizedBox(width: AppSpacing.md),
                Expanded(
                  // 등급 라벨은 1단의 주인공 — labelSmall(11sp)로는 아이콘 옆에서
                  // 너무 작게 읽혀 labelMedium(14sp) + w900(최대 굵기)으로 올린다.
                  child: Text(
                    _levelLabel,
                    style: AppTextTheme.labelMedium(
                        color: _iconColor, fw: FontWeight.w900),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (item.messageKey != 'steps')
                  // 시각은 보조 정보 — 크기는 라벨과 맞추되 굵기를 낮춰 위계를 유지한다.
                  Text(
                    _formatTime(item.receivedAt),
                    style: AppTextTheme.labelMedium(
                        color: GuardianPalette.accent, fw: FontWeight.w500),
                  ),
              ],
            ),
            // 1단 아래 여백은 sm(8) — 구분선 위쪽을 좁혀 1단을 더 조이고,
            // 선 아래는 md(12)로 두어 본문이 선에 붙지 않게 한다(의도적 비대칭).
            SizedBox(height: AppSpacing.sm),
            // 1단/2단 구분선 — 중립 회색 대신 **등급 색을 옅게** 깐다.
            // 카드 배경이 이미 등급 계열 톤이라 회색 실선은 이물감이 크고,
            // 아이콘 배지(alpha 0.15)와 같은 계열을 쓰면 카드 안에 자연스럽게 녹는다.
            // 높이는 screenutil로 스케일하지 않는다 — 헤어라인은 기기가 커져도
            // 굵어지면 안 된다.
            Container(height: 1, color: _iconColor.withValues(alpha: 0.2)),
            SizedBox(height: AppSpacing.md),
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '${item.displayName} - ',
                    style: AppTextTheme.bodyMedium(fw: FontWeight.w600),
                  ),
                  TextSpan(
                    text: _localizedBody,
                    style: AppTextTheme.bodyMedium(),
                  ),
                ],
              ),
            ),
            // 지도 버튼 — 긴급 요청 위치 + 대상자가 안부 알림을 탭해 보낸 위치 공유(2026-12-07).
            if ((item.messageKey == 'emergency' ||
                    item.messageKey == 'location_share') &&
                item.hasLocation) ...[
              SizedBox(height: 8.h),
              Align(
                alignment: Alignment.centerLeft,
                // 종이 디자인: 위치 보기는 카드 안 유일한 동작이라 등급색 테두리 알약 버튼으로 세운다.
                // 문구 앞에 이미 🗺️가 있어 별도 지도 아이콘은 두지 않는다.
                child: OutlinedButton(
                  onPressed: () {
                    AppNav.toNamed(
                      AppRoutes.guardianEmergencyMap,
                      arguments: {
                        'lat': item.locationLat,
                        'lng': item.locationLng,
                        'accuracy': item.locationAccuracy,
                        'capturedAt': item.locationCapturedAt ?? item.receivedAt,
                        'subjectNickname': item.nickname ?? '',
                        'inviteCode': item.inviteCode ?? '',
                        // 지도 제목 — 위치 공유는 '긴급 위치'가 아니다.
                        'isShare': item.messageKey == 'location_share',
                      },
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    minimumSize: Size(48.w, 44.h),
                    foregroundColor: AppColors.onSurface,
                    side: BorderSide(color: _iconColor, width: PaperStyle.line),
                    shape: const StadiumBorder(),
                  ),
                  child: Text('notifications_view_location'.tr,
                      style: AppTextTheme.labelMedium(fw: FontWeight.w700)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) => formatTimeOfDay(dt.hour, dt.minute);

  String _stepsBody(Object? raw) {
    final n = NumberText.parse(raw);
    return n != null
        ? NumberText.tr('noti_steps_body', 'steps', n)
        : 'noti_steps_body'.trParams({'steps': '${raw ?? ''}'});
  }

  /// message_key 기반 로컬 번역 본문 (없으면 서버 제공 body 사용)
  String get _localizedBody {
    final key = item.messageKey;
    final p = item.messageParams ?? {};
    if (key == null) return item.body;
    return switch (key) {
      'auto_report'         => 'noti_auto_report_body'.tr,
      'manual_report'       => 'noti_manual_report_body'.tr,
      'battery_low'         => 'noti_battery_low_body'.tr,
      'battery_dead'        => 'noti_battery_dead_body'.trParams({'battery_level': '${p['battery_level'] ?? ''}'}),
      'caution_suspicious'  => 'noti_caution_suspicious_body'.tr,
      'caution_missing'     => 'noti_caution_missing_body'.tr,
      'warning'             => 'noti_warning_body'.tr,
      'warning_suspicious'  => 'noti_warning_suspicious_body'.tr,
      'urgent'              => 'noti_urgent_body'.trParams({'days': '${p['days'] ?? ''}'}),
      'urgent_suspicious'   => 'noti_urgent_suspicious_body'.trParams({'days': '${p['days'] ?? ''}'}),
      // 서버는 ko 형식("1,234")으로 저장한다 — 숫자로 되돌려 이 기기 언어 형식으로 다시 찍는다.
      // 비공개 대상자는 숫자를 숨기고 그날 활동량 등급만(보호자 Push 본문과 같은 문장).
      'steps'               => activityOnly
                                  ? (todayActivityLabel(NumberText.parse(p['steps'])) ?? _stepsBody(p['steps']))
                                  : _stepsBody(p['steps']),
      'emergency'           => (p['note'] as String?)?.trim().isNotEmpty == true
                                  ? (p['note'] as String).trim()
                                  : 'noti_emergency_body'.tr,
      'resolved'            => 'noti_resolved_body'.tr,
      'location_share'      => 'noti_location_share_body'.tr,
      'cleared_by_guardian' => 'noti_cleared_by_guardian_body'.tr,
      _                     => item.body,
    };
  }

  /// 알림 카드 표시 등급 — 서버 alert_level은 모든 정보성 알림을 'info'로 묶지만,
  /// UX상 "안부 정상 확인"과 "참고용 정보(걸음수/배터리)"를 분리해서 표시한다.
  /// message_key 기준으로 normal / info를 구분하고, 나머지는 alert_level fallback.
  _DisplayLevel get _displayLevel {
    switch (item.messageKey) {
      case 'auto_report':
      case 'manual_report':
      case 'resolved':
      case 'cleared_by_guardian':
        return _DisplayLevel.normal;
      case 'battery_low':
      case 'battery_dead':
      case 'steps':
        return _DisplayLevel.info;
    }
    return switch (item.level) {
      AlertLevel.urgent  => _DisplayLevel.urgent,
      AlertLevel.warning => _DisplayLevel.warning,
      AlertLevel.caution => _DisplayLevel.caution,
      AlertLevel.info    => _DisplayLevel.info,
      AlertLevel.health  => _DisplayLevel.info,
    };
  }

  bool get _isAlert =>
      _displayLevel == _DisplayLevel.urgent ||
      _displayLevel == _DisplayLevel.warning ||
      _displayLevel == _DisplayLevel.caution;

  /// 주의·경고·긴급 카드 바탕 — 대시보드 대상자 카드와 같은 값(라이트), 다크는 기존 색.
  Color get _alertBackground {
    final dark = AppColors.isDark;
    return switch (_displayLevel) {
      _DisplayLevel.urgent  => dark ? const Color(0xFF4E0000) : const Color(0xFFFFDCE0),
      _DisplayLevel.warning => dark ? const Color(0xFF4E2000) : const Color(0xFFFFDDB2),
      _ => dark ? const Color(0xFF2E2E00) : const Color(0xFFFFF4B8),
    };
  }

  Color get _iconColor => switch (_displayLevel) {
        _DisplayLevel.urgent  => const Color(0xFFE53935),
        _DisplayLevel.warning => const Color(0xFFFF9800),
        _DisplayLevel.caution => const Color(0xFFFFC107),
        _DisplayLevel.info    => item.isBatteryRelated
            ? const Color(0xFF7B1FA2)
            : const Color(0xFF4355B9),
        _DisplayLevel.normal  => const Color(0xFF43A047),
      };

  IconData get _icon {
    if (item.messageKey == 'steps') return Icons.directions_walk_rounded;
    if (item.messageKey == 'location_share') return Icons.place_rounded;
    return switch (_displayLevel) {
      _DisplayLevel.urgent  => Icons.error_rounded,
      _DisplayLevel.warning => Icons.warning_amber_rounded,
      _DisplayLevel.caution => Icons.info_rounded,
      _DisplayLevel.info    => item.isBatteryRelated
          ? Icons.battery_alert_rounded
          : Icons.notifications_rounded,
      _DisplayLevel.normal  => Icons.check_circle_rounded,
    };
  }

  String get _levelLabel => switch (_displayLevel) {
        _DisplayLevel.urgent  => 'notifications_level_urgent'.tr,
        _DisplayLevel.warning => 'notifications_level_warning'.tr,
        _DisplayLevel.caution => 'notifications_level_caution'.tr,
        _DisplayLevel.info    => 'notifications_level_info'.tr,
        // 다이얼로그 안내의 "정상" 라벨과 통일 (notifications_level_health = "정상")
        _DisplayLevel.normal  => 'notifications_level_health'.tr,
      };
}

enum _DisplayLevel { normal, info, caution, warning, urgent }

// ─── 빈 상태 ──────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.notifications_off_rounded,
            size: 80.w,
            color: AppColors.textTertiary.withValues(alpha: 0.4),
          ),
          SizedBox(height: AppSpacing.lg),
          Text(
            'notifications_empty'.tr,
            style: AppTextTheme.bodyLarge(color: AppColors.textTertiary),
          ),
        ],
      ),
    );
  }
}
