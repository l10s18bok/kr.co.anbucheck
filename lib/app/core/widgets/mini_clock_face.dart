import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 작은 시계 얼굴 — 안부 홈 「안부 보고 예정 시각」 시계와 같은 문법의 정지 그림(2026-12-12).
///
/// 12시에서 시침까지 옅게 차오르는 호 + 12·3·6·9 눈금 + 시침·분침.
/// 움직이지 않는다(안부 홈 시계만 움직인다). 다른 화면에서 "이 사람의 안부 시각"을
/// 한눈에 보이게 할 때 쓴다.
class MiniClockFace extends StatelessWidget {
  final int hour;
  final int minute;
  final double size;
  final Color color;

  const MiniClockFace({
    super.key,
    required this.hour,
    required this.minute,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MiniClockPainter(hour: hour, minute: minute, color: color),
      ),
    );
  }
}

class _MiniClockPainter extends CustomPainter {
  _MiniClockPainter({required this.hour, required this.minute, required this.color});

  final int hour;
  final int minute;
  final Color color;

  static double _angle(double turn) => turn * 2 * math.pi - math.pi / 2;
  static Offset _dir(double a) => Offset(math.cos(a), math.sin(a));

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = size.width * 0.07;
    final r = size.width / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    final hourTurn = ((hour % 12) + minute / 60) / 12;
    final minTurn = minute / 60;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = color.withValues(alpha: 0.12),
    );
    if (hourTurn > 0.001) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        hourTurn * 2 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.45),
      );
    }

    final tick = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = size.width * 0.03
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final d = _dir(_angle(i / 4));
      canvas.drawLine(c + d * (r - stroke * 1.4), c + d * (r - stroke * 2.4), tick);
    }

    final hand = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      c,
      c + _dir(_angle(minTurn)) * r * 0.66,
      hand..strokeWidth = size.width * 0.04,
    );
    canvas.drawLine(
      c,
      c + _dir(_angle(hourTurn)) * r * 0.46,
      hand..strokeWidth = size.width * 0.065,
    );
    canvas.drawCircle(c, size.width * 0.055, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MiniClockPainter old) =>
      old.hour != hour || old.minute != minute || old.color != color;
}
