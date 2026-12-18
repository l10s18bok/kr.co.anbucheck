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
        // 종이 디자인: 그림자 없음(2026-12-12) — 윗선 테두리가 바탕과의 경계 역할을 한다.
      ),
      child: Stack(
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
          // 윗선 테두리 — 움직이는 빛은 뺐다(2026-12-18 사용자 결정). 빛이 늘 움직여 저사양 안드로이드에서
          // 그리기 부하가 20~40%p 더 들었다(갤럭시 A32 실측, 대시보드 52~70% → 31%).
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _TopEdgeLinePainter(radius: _radius.r)))),
        ],
      ),
    );
  }
}

/// 탭바 윗선 테두리 — 왼쪽 모서리 곡선 → 위쪽 직선 → 오른쪽 모서리 곡선. 종이 디자인의 기본 테두리.
class _TopEdgeLinePainter extends CustomPainter {
  _TopEdgeLinePainter({required this.radius}) : dark = AppColors.isDark;

  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final r = math.min(radius, size.height / 2);
    final edge = Path()
      ..moveTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(size.width - r, 0)
      ..arcToPoint(Offset(size.width, r), radius: Radius.circular(r));
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = PaperStyle.line
        // 다크는 남색 탭바 위에서 잘 보이게 밝은 회청색(2026-12-18 사용자 요청) — 라이트는 카드와 같은 테두리
        ..color = dark ? const Color(0xFF9AA2C8) : PaperStyle.neutralLine,
    );
  }

  @override
  bool shouldRepaint(covariant _TopEdgeLinePainter old) => old.dark != dark || old.radius != radius;
}
