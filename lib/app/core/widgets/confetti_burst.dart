import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 폭죽 + 색종이 — 양쪽 아래에서 한 번 터지고 색종이가 흩날리며 내려온다. 한 번만 재생하고 사라진다.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key});

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));
  final _pieces = _Piece.generate();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 움직임 줄이기를 켠 사람에게는 보여 주지 않는다.
    if (!MediaQuery.disableAnimationsOf(context) && _c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: _ConfettiPainter(_c, _pieces), size: Size.infinite),
      );
}

class _Piece {
  _Piece({
    required this.fromLeft,
    required this.delay,
    required this.angle,
    required this.speed,
    required this.drift,
    required this.sway,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });

  final bool fromLeft;
  final double delay;
  final double angle;
  final double speed;
  final double drift;
  final double sway;
  final double spin;
  final double size;
  final Color color;
  final bool round;

  static const _colors = [
    Color(0xFFFFC53D),
    Color(0xFFFF7A59),
    Color(0xFF5366D3),
    Color(0xFF2CC5A0),
    Color(0xFFE85D9E),
    Color(0xFF8FB4FF),
  ];

  static List<_Piece> generate() {
    final r = math.Random();
    return List.generate(130, (i) {
      final left = i.isEven;
      final angle = (50 + r.nextDouble() * 34) * math.pi / 180; // 위쪽으로 50~84도
      return _Piece(
        fromLeft: left,
        delay: r.nextDouble() * 0.28,
        angle: angle,
        speed: 0.62 + r.nextDouble() * 0.62,
        drift: (r.nextDouble() - 0.5) * 0.16,
        sway: r.nextDouble() * math.pi * 2,
        spin: 3 + r.nextDouble() * 7,
        size: 6 + r.nextDouble() * 7,
        color: _colors[r.nextInt(_colors.length)],
        round: r.nextDouble() < 0.25,
      );
    });
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.pieces) : super(repaint: t);

  final Animation<double> t;
  final List<_Piece> pieces;

  static const _seconds = 5.2;

  @override
  void paint(Canvas canvas, Size size) {
    if (!t.isAnimating) return; // 시작 전·끝난 뒤에는 아무것도 남기지 않는다
    final now = t.value * _seconds;
    for (final p in pieces) {
      final s = now - p.delay;
      if (s < 0) continue;
      // 터질 때는 빠르게 솟고(공기 저항으로 곧 느려짐) 그 뒤로는 흔들리며 천천히 떨어진다.
      final k = 1 - math.exp(-2.6 * s);
      final rise = math.sin(p.angle) * p.speed * k * size.height * 0.92;
      final side = math.cos(p.angle) * p.speed * k * size.width * 1.1;
      final fall = 0.5 * 0.085 * s * s * size.height;
      final x = (p.fromLeft ? side : size.width - side) +
          math.sin(s * 2.4 + p.sway) * 12 +
          p.drift * s * size.width * 0.4;
      final y = size.height * 0.98 - rise + fall;
      if (y > size.height + 20) continue;
      final fade = ((_seconds - now) / 0.9).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(s * p.spin * 0.6);
      canvas.scale(1, math.cos(s * p.spin).abs() * 0.85 + 0.15); // 뒤집히며 떨어지는 종이
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 1.45),
            const Radius.circular(1.6),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
