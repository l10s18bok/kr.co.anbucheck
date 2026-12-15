import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';

/// 다이얼로그·스낵바가 함께 쓰는 빛나는 부품(2026-12-11 새 디자인 — 업데이트 다이얼로그와 같은 결).
///
/// · [GlowTone] 의미 톤 — 배지·주 버튼·남은 시간 막대의 색을 정한다
/// · [GlowPalette] 라이트/다크 카드 면
/// · [ToneBadge] 톤 배지(튀어나오며 등장 + 퍼지는 고리)
/// · [GlowPillButton] 그라데이션 알약 버튼(빛이 한 번씩 훑고 지나간다)
/// · [CountdownBar] 남은 시간 막대
enum GlowTone {
  /// 일반 안내·확인
  neutral,

  /// 성공·정상 결과
  success,

  /// 실패·되돌릴 수 없는 동작(탈퇴·삭제)
  danger,
}

class GlowPalette {
  GlowPalette._();

  /// 카드 면 — 라이트는 흰색에서 옅은 남보라로, 다크는 깊은 남색에서 더 어두운 남색으로.
  static List<Color> card({required bool dark}) => dark
      ? const [Color(0xF22B3150), Color(0xF5151829)]
      : const [Color(0xF7FFFFFF), Color(0xF5EDEFFF)];

  /// 카드 둘레 빛(1px 테두리 대신 — 디자인 시스템).
  static List<BoxShadow> cardGlow({required bool dark, GlowTone tone = GlowTone.neutral}) {
    final accent = accentOf(tone, dark: dark);
    return dark
        ? [
            BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 40, offset: const Offset(0, 18)),
            BoxShadow(color: accent.withValues(alpha: 0.22), blurRadius: 60, spreadRadius: -6),
          ]
        : [
            BoxShadow(color: accent.withValues(alpha: 0.20), blurRadius: 48, offset: const Offset(0, 18)),
            BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 12, offset: const Offset(0, 4)),
          ];
  }

  /// 톤별 그라데이션(배지·주 버튼).
  static List<Color> gradientOf(GlowTone tone, {required bool dark}) => switch (tone) {
        GlowTone.neutral =>
          dark ? const [Color(0xFF70F5E2), Color(0xFF9AA5FF)] : const [Color(0xFF4355B9), Color(0xFF7C6CF0)],
        GlowTone.success =>
          dark ? const [Color(0xFF5EEAD4), Color(0xFF34D399)] : const [Color(0xFF0F9E8E), Color(0xFF2CC5A0)],
        GlowTone.danger =>
          dark ? const [Color(0xFFFF6B6B), Color(0xFFFF9F6E)] : const [Color(0xFFD32F2F), Color(0xFFFF6E4A)],
      };

  /// 톤 대표색(빛·막대 바탕).
  static Color accentOf(GlowTone tone, {required bool dark}) => gradientOf(tone, dark: dark).first;

  /// 그라데이션 위 글자색 — 다크의 밝은 민트 버튼만 어두운 글자.
  static Color onGradient(GlowTone tone, {required bool dark}) =>
      dark && tone != GlowTone.danger ? const Color(0xFF1A1C1C) : Colors.white;
}

/// 톤 배지 — 등장할 때 튀어나오고, 둘레로 고리가 천천히 퍼진다. [shake]면 등장 뒤 한 번 흔들린다(실패).
class ToneBadge extends StatefulWidget {
  const ToneBadge({
    super.key,
    required this.tone,
    required this.icon,
    this.size = 60,
    this.shake = false,
  });

  final GlowTone tone;
  final IconData icon;
  final double size;
  final bool shake;

  @override
  State<ToneBadge> createState() => _ToneBadgeState();
}

class _ToneBadgeState extends State<ToneBadge> with TickerProviderStateMixin {
  late final AnimationController _entry =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _entry.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final colors = GlowPalette.gradientOf(widget.tone, dark: dark);
    final s = widget.size;
    final box = s * 1.7; // 고리가 퍼질 자리
    return SizedBox(
      width: box,
      height: box,
      child: AnimatedBuilder(
        animation: Listenable.merge([_entry, _loop]),
        builder: (context, _) {
          final t = _entry.value;
          // 0~0.55: 튀어나옴, 0.55~1: (실패면) 좌우로 흔들림
          final pop = Curves.elasticOut.transform((t / 0.55).clamp(0.0, 1.0));
          var dx = 0.0;
          if (widget.shake && t > 0.55) {
            final k = (t - 0.55) / 0.45;
            dx = math.sin(k * math.pi * 6) * (1 - k) * s * 0.10;
          }
          return CustomPaint(
            painter: _BadgeRingPainter(_loop.value, colors.first, dark: dark),
            child: Center(
              child: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: 0.4 + 0.6 * pop,
                  child: Container(
                    width: s,
                    height: s,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: colors,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: colors.first.withValues(alpha: dark ? 0.45 : 0.38),
                          blurRadius: s * 0.45,
                          offset: Offset(0, s * 0.12),
                        ),
                      ],
                    ),
                    child: Icon(
                      widget.icon,
                      size: s * 0.52,
                      color: GlowPalette.onGradient(widget.tone, dark: dark),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BadgeRingPainter extends CustomPainter {
  _BadgeRingPainter(this.t, this.color, {required this.dark});

  final double t;
  final Color color;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final base = size.shortestSide / 1.7 / 2; // 배지 반지름
    final room = size.shortestSide / 2 - base;
    for (var i = 0; i < 2; i++) {
      final p = (t + i / 2) % 1;
      final alpha = (dark ? 0.42 : 0.32) * (1 - p) * math.min(1, p * 5);
      canvas.drawCircle(
        c,
        base + room * p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BadgeRingPainter old) => old.t != t || old.color != color;
}

/// 그라데이션 알약 버튼 — 빛줄기가 주기적으로 훑고 지나간다. 눌림 영역은 버튼 전체.
class GlowPillButton extends StatefulWidget {
  const GlowPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = GlowTone.neutral,
    this.height = 64,
    this.fontSize = 17,
    this.expand = true,
    this.colors,
    this.foreground,
    this.icon,
    this.maxLines = 2,
  });

  final String label;

  /// 톤 대신 쓸 그라데이션 색(예: 대시보드 카드의 주의·경고·긴급 색). 없으면 [tone]을 따른다.
  final List<Color>? colors;

  /// [colors]를 줄 때의 글자·아이콘 색. 없으면 [tone] 기준.
  final Color? foreground;

  /// 글자 앞 아이콘(선택).
  final IconData? icon;

  final int maxLines;
  final VoidCallback? onPressed;
  final GlowTone tone;
  final double height;
  final double fontSize;

  /// true면 가로를 꽉 채운다. false면 글자 폭 + 여백.
  final bool expand;

  @override
  State<GlowPillButton> createState() => _GlowPillButtonState();
}

class _GlowPillButtonState extends State<GlowPillButton> with SingleTickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final colors = widget.colors ?? GlowPalette.gradientOf(widget.tone, dark: dark);
    final fg = widget.foreground ?? GlowPalette.onGradient(widget.tone, dark: dark);
    final radius = BorderRadius.circular(widget.height / 2);
    final text = Text(
      widget.label,
      textAlign: TextAlign.center,
      maxLines: widget.maxLines,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: fg, fontSize: widget.fontSize, fontWeight: FontWeight.w800, height: 1.2),
    );
    final Widget label = widget.icon == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: widget.fontSize * 1.3, color: fg),
              SizedBox(width: widget.fontSize * 0.4),
              Flexible(child: text),
            ],
          );
    final enabled = widget.onPressed != null;
    final button = Container(
      constraints: BoxConstraints(minHeight: widget.height, minWidth: widget.expand ? double.infinity : 0),
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(colors: colors),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: dark ? 0.40 : 0.32),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onPressed,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 빛줄기 — 주기의 앞 40% 동안만 왼쪽에서 오른쪽으로 지나간다.
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _loop,
                      builder: (_, _) {
                        final p = _loop.value / 0.4;
                        if (p > 1 || !enabled) return const SizedBox.shrink();
                        return FractionallySizedBox(
                          alignment: Alignment(-1.6 + 3.2 * p, 0),
                          widthFactor: 0.35,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.white.withValues(alpha: 0),
                                  Colors.white.withValues(alpha: 0.38),
                                  Colors.white.withValues(alpha: 0),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Padding(
                  // 위아래 여백은 버튼 높이가 글자 높이보다 넉넉할 때만 10 — 세로가 짧은 창에서 높이가 작게 오면
                  // (대시보드 전화 버튼, 폴더블 접은 가로 약 21) 고정 여백 20이 글자를 잘라 버렸다(2026-12-12).
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.expand ? 20 : 22,
                    vertical: ((widget.height - widget.fontSize * 1.4) / 2).clamp(0.0, 10.0),
                  ),
                  child: label,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // 누를 수 없을 때는 흐리게 보인다.
    return enabled ? button : Opacity(opacity: 0.4, child: button);
  }
}

/// 테두리를 따라 도는 빛 — 자식 위에 둥근 사각 테두리를 그리고, 그 위로 밝은 빛 한 줄기가 계속 돈다
/// (설정의 「내 안전 코드 확인」, 2026-12-12 사용자 요청). 바탕은 칠하지 않는다.
class RunningBorder extends StatefulWidget {
  const RunningBorder({
    super.key,
    required this.child,
    required this.colors,
    required this.radius,
    this.baseColor,
    this.baseWidth = 0.4,
    this.strokeWidth = 2,
    this.period = const Duration(milliseconds: 3200),
  });

  final Widget child;

  /// 도는 빛줄기 색(꼬리 → 머리 순).
  final List<Color> colors;
  final double radius;

  /// 빛이 지나가지 않는 곳의 얇은 테두리 색(없으면 [colors]의 첫 색을 옅게).
  final Color? baseColor;
  final double baseWidth;
  final double strokeWidth;
  final Duration period;

  @override
  State<RunningBorder> createState() => _RunningBorderState();
}

class _RunningBorderState extends State<RunningBorder> with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _RunningBorderPainter(
        progress: _loop,
        colors: widget.colors,
        radius: widget.radius,
        baseColor: widget.baseColor ?? widget.colors.first.withValues(alpha: 0.5),
        baseWidth: widget.baseWidth,
        strokeWidth: widget.strokeWidth,
      ),
      child: widget.child,
    );
  }
}

class _RunningBorderPainter extends CustomPainter {
  _RunningBorderPainter({
    required this.progress,
    required this.colors,
    required this.radius,
    required this.baseColor,
    required this.baseWidth,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final List<Color> colors;
  final double radius;
  final Color baseColor;
  final double baseWidth;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(strokeWidth / 2), Radius.circular(radius));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseWidth
        ..color = baseColor,
    );
    // 빛줄기 — 전체 둘레의 약 30%, 꼬리는 투명에서 시작해 머리에서 가장 밝다.
    final tail = colors.first.withValues(alpha: 0);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [tail, ...colors, tail],
          stops: [
            0.0,
            for (var i = 0; i < colors.length; i++) 0.12 + 0.18 * (i + 1) / colors.length,
            0.301,
          ],
          transform: GradientRotation(progress.value * 2 * math.pi),
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RunningBorderPainter old) =>
      old.colors != colors || old.baseColor != baseColor || old.radius != radius;
}

/// 남은 시간 막대 — [duration] 동안 가득 찬 상태에서 0으로 줄어든다.
class CountdownBar extends StatefulWidget {
  const CountdownBar({super.key, required this.duration, this.tone = GlowTone.neutral});

  final Duration duration;
  final GlowTone tone;

  @override
  State<CountdownBar> createState() => _CountdownBarState();
}

class _CountdownBarState extends State<CountdownBar> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final colors = GlowPalette.gradientOf(widget.tone, dark: dark);
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        height: 3,
        child: ColoredBox(
          color: colors.first.withValues(alpha: dark ? 0.16 : 0.12),
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 1 - _c.value,
              child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: colors))),
            ),
          ),
        ),
      ),
    );
  }
}
