import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// 안전 코드 표시 + 복사/공유 히어로 카드 — S/G+S 공통
///
/// 화면의 주인공이므로 딥 블루 그라데이션으로 채워 시선을 먼저 잡는다.
///
/// **Teal을 쓰지 않는 이유**: 주 버튼(안전 보고하기)이 브랜드 Teal 솔리드라
/// 같은 계열을 쓰면 "정보 카드"와 "버튼"이 다시 한 덩어리로 읽힌다. 색상 계열
/// 자체를 갈라 두면 채움 방식이 비슷해도 역할이 즉시 구분된다.
///
/// 보호자 모드 Indigo(#4355B9)와도 일부러 거리를 둔 네이비~아주르 계열이다 —
/// 대상자 화면에서 보호자 모드 색을 그대로 쓰면 모드 구분이 흐려진다.
///
/// 카드 내부의 복사/공유만 원형 아이콘 버튼으로 눌리는 요소임을 드러낸다.
/// 배경의 반투명 원 두 개는 천천히 떠다닌다(2026-12-12 사용자 요청).
class InviteCodeShareCard extends StatefulWidget {
  final String inviteCode;
  final bool isDark;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  const InviteCodeShareCard({
    super.key,
    required this.inviteCode,
    required this.isDark,
    required this.onCopy,
    required this.onShare,
  });

  @override
  State<InviteCodeShareCard> createState() => _InviteCodeShareCardState();
}

class _InviteCodeShareCardState extends State<InviteCodeShareCard>
    with SingleTickerProviderStateMixin {
  // 원이 한 바퀴 떠도는 주기. 움직임은 모두 이 주기의 정수 배라 경계에서 튀지 않는다.
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  String get inviteCode => widget.inviteCode;
  bool get isDark => widget.isDark;
  VoidCallback get onCopy => widget.onCopy;
  VoidCallback get onShare => widget.onShare;

  @override
  Widget build(BuildContext context) {
    final hasCode = inviteCode.isNotEmpty;
    final radius = BorderRadius.circular(16.r);

    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isDark
                ? const [Color(0xFF0A2138), Color(0xFF123F63)]
                : const [Color(0xFF123C63), Color(0xFF1D6FA5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: radius,
        ),
        child: Stack(
          children: [
            // 은은한 원형 액센트 (ClipRRect로 카드 밖은 잘려나감) — 천천히 떠다닌다.
            // 이 층만 다시 그리고 글자·버튼은 그대로 둔다(RepaintBoundary), 터치는 통과(IgnorePointer).
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: AnimatedBuilder(
                    animation: _drift,
                    builder: (_, _) {
                      final a = _drift.value * 2 * math.pi;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            right: -34.w,
                            top: -46.w,
                            child: Transform.translate(
                              offset: Offset(math.sin(a) * 22.w, math.cos(a) * 14.w),
                              child: Transform.scale(
                                scale: 1 + 0.06 * math.sin(a * 2),
                                child: _accentCircle(132.w, 0.07),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 46.w,
                            bottom: -56.w,
                            child: Transform.translate(
                              offset: Offset(-math.cos(a) * 30.w, math.sin(a * 2) * 10.w),
                              child: Transform.scale(
                                scale: 1 + 0.08 * math.cos(a),
                                child: _accentCircle(118.w, 0.05),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
            Padding(
              // 좌우 여백은 반드시 같은 값을 쓴다 — 우측만 좁히면 아이콘 버튼은
              // 여유로워지지만 그 아래 큰 코드 텍스트가 카드 모서리에 붙어 보인다.
              padding: EdgeInsets.fromLTRB(
                AppSpacing.sp4,
                AppSpacing.lg,
                AppSpacing.sp4,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'SAFETY SHARE CODE',
                          style: AppTextTheme.labelSmall(
                            color: Colors.white.withValues(alpha: 0.75),
                            fw: FontWeight.w700,
                          ).copyWith(letterSpacing: 1.4),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      _CircleIconButton(
                        icon: Icons.copy_rounded,
                        onTap: onCopy,
                      ),
                      SizedBox(width: AppSpacing.sm),
                      _CircleIconButton(
                        icon: Icons.share_rounded,
                        onTap: onShare,
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.vmd),
                  // 긴 코드/큰 글씨 접근성에서도 줄바꿈 없이 축소되도록 FittedBox
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hasCode ? inviteCode : '---  ----',
                        style: TextStyle(
                          fontSize: 42.sp,
                          fontWeight: FontWeight.w800,
                          color: hasCode
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.35),
                          letterSpacing: 3,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _accentCircle(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: alpha),
      shape: BoxShape.circle,
    ),
  );
}

/// 히어로 카드 위의 반투명 원형 아이콘 버튼 (복사/공유)
class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      // 히어로 카드 자체는 테두리 없이 두되, 그 위의 "버튼"만 테두리를 갖는다.
      shape: CircleBorder(
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 42.w,
          height: 42.w,
          child: Icon(icon, size: 20.w, color: Colors.white),
        ),
      ),
    );
  }
}
