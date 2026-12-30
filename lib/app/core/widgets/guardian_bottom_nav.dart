import 'dart:io';
import 'dart:math' as math;

import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/widgets/groove_widgets.dart';
import 'package:anbucheck/app/core/widgets/split_shell.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 보호자 모드 공통 하단 네비게이션 바 — 고른 칸의 알약이 튕기며 옮겨 간다([GrooveTabs]).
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
      return Obx(() => _buildBar(context, SplitPaneState.tab, inSplit: true));
    }
    return _buildBar(context, currentIndex);
  }

  /// 위아래 여백 — 탭 줄([tabHeight])과 더해 기본 하단 탭과 같은 56이다.
  static const _gap = (kBottomNavigationBarHeight - tabHeight) / 2;

  /// 메뉴 아래 여백. 안드로이드는 시스템 버튼 자리를 그대로 비우고, iOS는 홈 막대 위의 빈 자리를 조금 쓴다.
  static double _bottomGap(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return Platform.isIOS && inset > 0 ? math.max(inset - 8, _gap) : inset + _gap;
  }

  Widget _buildBar(BuildContext context, int? activeIndex, {bool inSplit = false}) {
    final currentIndex = activeIndex ?? 0;
    // 양 끝이 둥근 윗선만 두고 파인 바탕은 두지 않는다(2026-12-23 사용자 결정).
    // 선은 고정이다 — 움직이는 빛은 저사양 안드로이드 부하 때문에 뺐다(2026-12-18, 갤럭시 A32 실측 52~70% → 31%).
    return CustomPaint(
      foregroundPainter: _TopEdgeLinePainter(radius: _radius.r),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GuardianPalette.navBar,
          borderRadius: BorderRadius.vertical(top: Radius.circular(_radius.r)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, _gap, 12, _bottomGap(context)),
          child: GrooveTabs(
            index: currentIndex,
            tabs: [
              GrooveTab(Icons.home_rounded, 'nav_home'.tr),
              GrooveTab(Icons.link_rounded, 'nav_connection'.tr),
              GrooveTab(Icons.notifications_rounded, 'nav_notification'.tr),
              GrooveTab(Icons.settings_rounded, 'nav_settings'.tr),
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
