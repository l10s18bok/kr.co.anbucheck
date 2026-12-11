import 'dart:math' as math;

import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/widgets/split_shell.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 보호자 모드 공통 하단 네비게이션 바
class GuardianBottomNav extends StatelessWidget {
  const GuardianBottomNav({super.key, required this.currentIndex});

  final int currentIndex;

  static const _radius = 20.0;

  @override
  Widget build(BuildContext context) {
    // 분할 화면의 오른쪽 pane 안 페이지는 탭바를 그리지 않는다(왼쪽 대시보드의 탭바를 공유).
    if (PaneScope.of(context)) return const SizedBox.shrink();
    // 분할 화면의 왼쪽(대시보드)에서는 오른쪽 pane의 탭을 강조한다.
    // pane이 비어 있으면(전폭 대시보드) 홈을 강조한다. 홈 탭을 누르면 pane을 닫아 전폭으로 복귀.
    if (SplitLeftScope.of(context)) {
      return Obx(() => _buildBar(SplitPaneState.tab, inSplit: true));
    }
    return _buildBar(currentIndex);
  }

  Widget _buildBar(int? activeIndex, {bool inSplit = false}) {
    final currentIndex = activeIndex ?? 0;
    final radius = BorderRadius.only(
      topLeft: Radius.circular(_radius.r),
      topRight: Radius.circular(_radius.r),
    );
    return Container(
      decoration: BoxDecoration(
        color: GuardianPalette.navBar,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: GuardianPalette.accent.withValues(alpha: AppColors.isDark ? 0.12 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Stack(
        clipBehavior: Clip.none, // 윗선 빛의 번짐이 위로 살짝 퍼지게
        children: [
          ClipRRect(
            borderRadius: radius,
            child: BottomNavigationBar(
              currentIndex: currentIndex,
              type: BottomNavigationBarType.fixed,
              backgroundColor: GuardianPalette.navBar,
              selectedItemColor: GuardianPalette.navSelected,
              unselectedItemColor: GuardianPalette.navUnselected,
              elevation: 0,
              selectedFontSize: 12.sp,
              unselectedFontSize: 12.sp,
              items: [
                BottomNavigationBarItem(
                    icon: const Icon(Icons.home_rounded), label: 'nav_home'.tr),
                BottomNavigationBarItem(
                    icon: const Icon(Icons.link_rounded), label: 'nav_connection'.tr),
                BottomNavigationBarItem(
                    icon: const Icon(Icons.notifications_rounded), label: 'nav_notification'.tr),
                BottomNavigationBarItem(
                    icon: const Icon(Icons.settings_rounded), label: 'nav_settings'.tr),
              ],
              onTap: (index) {
                if (inSplit && index == 0) {
                  // 홈 = 분할 해제: pane 스택을 비우면 대시보드가 전폭으로 돌아온다.
                  Get.nestedKey(1)?.currentState?.popUntil((r) => r.isFirst);
                  return;
                }
                if (index == currentIndex) return;
                switch (index) {
                  case 0:
                    AppNav.offNamed(AppRoutes.guardianDashboard);
                  case 1:
                    AppNav.offNamed(AppRoutes.guardianConnectionManagement);
                  case 2:
                    AppNav.offNamed(AppRoutes.guardianNotifications);
                  case 3:
                    AppNav.offNamed(AppRoutes.guardianSettings);
                }
              },
            ),
          ),
          // 윗선을 따라 빛이 천천히 좌우로 오간다(2026-12-11 사용자 요청 — 탭바 윗선 하나만 예외로 둔다).
          Positioned.fill(child: _TopEdgeGlow(radius: _radius.r)),
        ],
      ),
    );
  }
}

/// 탭바 윗선의 움직이는 빛. 탭바는 다시 그리지 않고 이 층만 다시 그린다(repaint).
class _TopEdgeGlow extends StatefulWidget {
  const _TopEdgeGlow({required this.radius});

  final double radius;

  @override
  State<_TopEdgeGlow> createState() => _TopEdgeGlowState();
}

class _TopEdgeGlowState extends State<_TopEdgeGlow> with SingleTickerProviderStateMixin {
  // 한 번 오가는 데(왼쪽→오른쪽→왼쪽) 9초.
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _TopEdgeGlowPainter(
            _c,
            radius: widget.radius,
            colors: GuardianPalette.glow,
            dark: AppColors.isDark,
          ),
        ),
      ),
    );
  }
}

class _TopEdgeGlowPainter extends CustomPainter {
  _TopEdgeGlowPainter(this.t, {required this.radius, required this.colors, required this.dark})
      : super(repaint: t);

  final Animation<double> t;
  final double radius;
  final List<Color> colors;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // 윗선 경로: 왼쪽 모서리 곡선 → 위쪽 직선 → 오른쪽 모서리 곡선.
    final r = math.min(radius, size.height / 2);
    final edge = Path()
      ..moveTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(size.width - r, 0)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r));

    // 빛 중심 x: 사인으로 부드럽게 좌우 왕복(양 끝에서 천천히).
    final phase = (1 - math.cos(t.value * 2 * math.pi)) / 2; // 0→1→0
    final cx = size.width * (0.08 + 0.84 * phase);
    final spread = size.width * 0.22;

    // 은은한 바탕 선 — 빛이 없는 곳도 윗선이 살짝 보이게.
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.first.withValues(alpha: dark ? 0.18 : 0.12),
    );

    final shader = LinearGradient(
      colors: [
        colors.first.withValues(alpha: 0),
        colors.first.withValues(alpha: 0.95),
        colors.last.withValues(alpha: 0.95),
        colors.last.withValues(alpha: 0),
      ],
      stops: const [0, 0.45, 0.55, 1],
    ).createShader(Rect.fromLTWH(cx - spread, 0, spread * 2, r));

    // 번짐(바깥 빛) + 선명한 선.
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
        ..shader = shader,
    );
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _TopEdgeGlowPainter old) =>
      old.dark != dark || old.radius != radius || old.colors != colors;
}
