import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';

/// 걸음수 비공개 대상자 카드의 그래프 자리에 그리는 활동량 애니메이션.
///
/// 등급([ActivityTier])마다 장면이 다르다 — 숫자 없이도 활동량이 한눈에 읽히게:
/// · 아주 활동적 → 달리는 사람 + 속도선 + 빠르게 흐르는 땅
/// · 활동적     → 걷는 사람 + 천천히 흐르는 땅 + 해
/// · 운동 필요   → 제자리에서 기지개(팔을 머리 위로) + 위로 오르는 화살표 — 다그치지 않고 권하는 톤
/// · 수집 중     → 발자국이 하나씩 찍혔다 사라짐(데이터를 모으는 중)
///
/// 색은 걸음수 막대 차트와 같은 체계다(라이트 남색 / 다크 형광 초록 + 주황 강조) — 같은 카드
/// 자리에서 공개·비공개 대상자가 섞여 보여도 한 화면처럼 보이게.
///
/// [active]가 false(슬라이드에서 보이지 않는 카드)면 멈춘다. 시스템 '애니메이션 줄이기'가 켜져
/// 있거나 [still]이면 대표 장면 한 장만 그린다.
class ActivityTierAnimation extends StatefulWidget {
  final ActivityTier tier;
  final bool active;

  /// true면 움직이지 않고 대표 장면 한 장만 그린다(구독 만료로 가린 카드 — 2026-12-03).
  final bool still;

  const ActivityTierAnimation({super.key, required this.tier, this.active = true, this.still = false});

  @override
  State<ActivityTierAnimation> createState() => _ActivityTierAnimationState();
}

class _ActivityTierAnimationState extends State<ActivityTierAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _reduceMotion = false;

  /// 등급별 한 주기 길이 — 달리기는 빠르게, 기지개·발자국은 느긋하게.
  static Duration _periodOf(ActivityTier t) => switch (t) {
        ActivityTier.veryActive => const Duration(milliseconds: 700),
        ActivityTier.active => const Duration(milliseconds: 1200),
        ActivityTier.needsExercise => const Duration(milliseconds: 2800),
        ActivityTier.collecting => const Duration(milliseconds: 3600),
      };

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: _periodOf(widget.tier));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _sync();
  }

  @override
  void didUpdateWidget(ActivityTierAnimation old) {
    super.didUpdateWidget(old);
    if (old.tier != widget.tier) _ctrl.duration = _periodOf(widget.tier);
    if (old.tier != widget.tier || old.active != widget.active || old.still != widget.still) _sync();
  }

  void _sync() {
    if (_reduceMotion || widget.still) {
      _ctrl.stop();
      // 대표 장면: 사람은 팔다리가 벌어진 자세(0.3), 발자국은 6개가 모두 찍힌 순간(0.75 — 0.82부터 사라짐)
      _ctrl.value = widget.tier == ActivityTier.collecting ? 0.75 : 0.3;
    } else if (widget.active) {
      if (!_ctrl.isAnimating) _ctrl.repeat();
    } else {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ActivityPainter(
            tier: widget.tier,
            t: _ctrl,
            main: dark ? const Color(0xFF39FF14) : const Color(0xFF1A237E),
            accent: const Color(0xFFFB8C00),
            ground: dark
                ? Colors.white.withValues(alpha: 0.28)
                : AppColors.textTertiary.withValues(alpha: 0.35),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ActivityPainter extends CustomPainter {
  final ActivityTier tier;
  final Animation<double> t;
  final Color main;
  final Color accent;
  final Color ground;

  _ActivityPainter({
    required this.tier,
    required this.t,
    required this.main,
    required this.accent,
    required this.ground,
  }) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final groundY = size.height * 0.88;
    // 사람 키 = 영역 높이의 72% — 카드 높이가 기기마다 달라도 비율로 맞춘다.
    final u = size.height * 0.72 / 7.4;
    switch (tier) {
      case ActivityTier.veryActive:
        _paintGround(canvas, size, groundY, speed: 2.0);
        _paintStrider(canvas, size, groundY, u, run: true);
      case ActivityTier.active:
        _paintGround(canvas, size, groundY, speed: 1.0);
        _paintSun(canvas, size, u);
        _paintStrider(canvas, size, groundY, u, run: false);
      case ActivityTier.needsExercise:
        _paintGround(canvas, size, groundY, speed: 0);
        _paintStretcher(canvas, size, groundY, u);
      case ActivityTier.collecting:
        _paintGround(canvas, size, groundY, speed: 0, faint: true);
        _paintFootprints(canvas, size, groundY, u);
    }
  }

  // ── 땅: 둥근 끝의 점선이 왼쪽으로 흐른다(speed 0이면 멈춤) ──────────────────
  void _paintGround(Canvas canvas, Size size, double y,
      {required double speed, bool faint = false}) {
    final paint = Paint()
      ..color = faint ? ground.withValues(alpha: ground.a * 0.6) : ground
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const dash = 14.0, gap = 10.0, period = dash + gap;
    // t 한 주기에 정확히 period × speed만큼 이동 → 주기가 바뀌어도 이음매 없이 반복된다.
    final shift = (t.value * period * speed) % period;
    final left = size.width * 0.06, right = size.width * 0.94;
    for (double x = left - shift; x < right; x += period) {
      final a = math.max(x, left), b = math.min(x + dash, right);
      if (b > a) canvas.drawLine(Offset(a, y), Offset(b, y), paint);
    }
  }

  // ── 걷기·달리기(옆모습): 발이 늘 땅에 닿도록 골반 높이를 매 프레임 맞춘다 ─────────
  void _paintStrider(Canvas canvas, Size size, double groundY, double u,
      {required bool run}) {
    final p = t.value * 2 * math.pi;
    final amp = run ? 0.78 : 0.42; // 허벅지 흔들림
    final kneeFlex = run ? 1.7 : 0.6; // 앞으로 내딛을 때 무릎 굽힘
    final armAmp = run ? 0.95 : 0.4;
    final elbow = run ? 1.45 : 0.25; // 팔꿈치 굽힘(달리기는 직각에 가깝게)
    final lean = run ? 0.3 : 0.06; // 상체 앞 기울기
    final thigh = 1.75 * u, shin = 1.75 * u, upper = 1.3 * u, fore = 1.2 * u;

    Offset seg(Offset from, double angle, double len) =>
        from + Offset(math.sin(angle), math.cos(angle)) * len;

    // 골반 원점 기준으로 두 다리를 먼저 계산해, 가장 낮은 발이 땅에 닿게 골반을 내린다.
    List<Offset> leg(double phase) {
      final a = amp * math.sin(phase);
      final s = a - kneeFlex * math.max(0, math.cos(phase));
      final knee = seg(Offset.zero, a, thigh);
      return [knee, seg(knee, s, shin)];
    }

    final nearRel = leg(p), farRel = leg(p + math.pi);
    final lowest = math.max(nearRel[1].dy, farRel[1].dy);
    final cx = size.width * (run ? 0.54 : 0.5);
    final hip = Offset(cx, groundY - lowest - u * 0.12);
    // leg()는 골반 원점 기준 — 실제 위치로 옮긴다
    final near = [for (final o in nearRel) hip + o];
    final far = [for (final o in farRel) hip + o];

    final shoulder = hip + Offset(math.sin(lean), -math.cos(lean)) * (2.2 * u);
    final head = shoulder + Offset(math.sin(lean), -math.cos(lean)) * (0.85 * u);

    List<Offset> arm(double phase) {
      final a = -armAmp * math.sin(phase);
      final elbowPt = seg(shoulder, a, upper);
      return [elbowPt, seg(elbowPt, a + elbow, fore)];
    }

    final nearArm = arm(p), farArm = arm(p + math.pi);
    final w = u * 0.62;
    final back = _limb(main.withValues(alpha: 0.38), w);
    final front = _limb(main, w);

    if (run) _paintSpeedLines(canvas, shoulder, hip, u);

    // 뒤쪽 팔다리 → 몸통·머리 → 앞쪽 팔다리 순서로 그려 깊이감을 준다.
    _poly(canvas, [hip, far[0], far[1]], back);
    _poly(canvas, [shoulder, farArm[0], farArm[1]], back);
    canvas.drawLine(hip, shoulder, front);
    canvas.drawCircle(head, 0.6 * u, Paint()..color = main);
    _poly(canvas, [hip, near[0], near[1]], front);
    _poly(canvas, [shoulder, nearArm[0], nearArm[1]], front);

    // 달리기: 발이 땅을 차는 순간 뒤로 흩어지는 먼지 두 점(주황)
    if (run) {
      final kick = (t.value * 2) % 1.0; // 한 주기에 두 번(양발)
      if (kick < 0.45) {
        final k = kick / 0.45;
        final dust = Paint()..color = accent.withValues(alpha: (1 - k) * 0.8);
        final base = Offset(cx - u * 0.6, groundY - u * 0.25);
        canvas.drawCircle(base + Offset(-k * u * 2.2, -k * u * 0.7), u * 0.22 * (1 - k * 0.5), dust);
        canvas.drawCircle(base + Offset(-k * u * 1.4, -k * u * 1.2), u * 0.16 * (1 - k * 0.5), dust);
      }
    }
  }

  void _paintSpeedLines(Canvas canvas, Offset shoulder, Offset hip, double u) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = u * 0.32;
    for (var i = 0; i < 3; i++) {
      // 선마다 위상을 어긋나게 해 번갈아 늘었다 줄어든다
      final ph = (t.value + i / 3) % 1.0;
      final len = u * (1.6 + 1.6 * math.sin(ph * math.pi));
      final y = shoulder.dy + (hip.dy - shoulder.dy) * (0.15 + i * 0.35);
      final x0 = hip.dx - u * (1.8 + (i == 1 ? 0.5 : 0));
      paint.color = accent.withValues(alpha: 0.35 + 0.45 * math.sin(ph * math.pi));
      canvas.drawLine(Offset(x0, y), Offset(x0 - len, y), paint);
    }
  }

  void _paintSun(Canvas canvas, Size size, double u) {
    final c = Offset(size.width * 0.82, size.height * 0.24);
    final r = u * 0.75;
    canvas.drawCircle(c, r, Paint()..color = accent.withValues(alpha: 0.9));
    final ray = Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..strokeWidth = u * 0.22
      ..strokeCap = StrokeCap.round;
    final rot = t.value * math.pi / 4; // 한 걸음 주기에 45° — 빛살 간격만큼이라 이음매 없이 돈다
    for (var i = 0; i < 8; i++) {
      final a = rot + i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r * 1.45), c + d * (r * 2.0), ray);
    }
  }

  // ── 운동 필요(앞모습): 팔을 옆에서 머리 위로 천천히 올렸다 내리는 기지개 ─────────
  void _paintStretcher(Canvas canvas, Size size, double groundY, double u) {
    final raw = (1 - math.cos(t.value * 2 * math.pi)) / 2; // 0→1→0
    final s = Curves.easeInOut.transform(raw);
    final cx = size.width * 0.5;
    final legLen = 3.4 * u;
    const spread = 0.17;
    final lift = s * u * 0.25; // 팔이 올라갈 때 발끝으로 살짝 선다
    final hip = Offset(cx, groundY - legLen * math.cos(spread) - u * 0.12 - lift);
    final shoulder = hip + Offset(0, -2.2 * u);
    final head = shoulder + Offset(0, -0.85 * u);

    final w = u * 0.62;
    final body = _limb(main, w);
    for (final dir in [-1.0, 1.0]) {
      canvas.drawLine(hip, hip + Offset(dir * math.sin(spread), math.cos(spread)) * legLen, body);
    }
    canvas.drawLine(hip, shoulder, body);
    canvas.drawCircle(head, 0.6 * u, Paint()..color = main);

    // 팔: 아래(몸 옆, 0.35rad)에서 머리 위(2.75rad)까지
    final armA = 0.35 + s * 2.4;
    final armLen = 2.45 * u;
    for (final dir in [-1.0, 1.0]) {
      final end = shoulder + Offset(dir * math.sin(armA), math.cos(armA)) * armLen;
      canvas.drawLine(shoulder, end, body);
    }

    // 몸 오른쪽에서 어깨→머리 높이로 오르는 주황 꺾쇠 두 개 — "조금 더 움직여 볼까요".
    // (머리 위에 두면 팔을 올렸을 때 영역 위로 잘린다 — 높이 계산상 머리가 이미 위쪽 25% 지점)
    final chev = Paint()
      ..color = accent
      ..strokeWidth = u * 0.32
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 2; i++) {
      final ph = (t.value * 2 + i * 0.5) % 1.0;
      final y = shoulder.dy + u * 1.2 - ph * u * 2.6;
      chev.color = accent.withValues(alpha: math.sin(ph * math.pi) * 0.9);
      final x = cx + u * 3.4;
      canvas.drawPath(
        Path()
          ..moveTo(x - u * 0.5, y + u * 0.35)
          ..lineTo(x, y - u * 0.1)
          ..lineTo(x + u * 0.5, y + u * 0.35),
        chev,
      );
    }
  }

  // ── 수집 중: 발자국이 왼쪽부터 하나씩 찍혔다가 주기 끝에 함께 사라진다 ─────────
  void _paintFootprints(Canvas canvas, Size size, double groundY, double u) {
    const n = 6;
    final v = t.value;
    final fadeOut = v > 0.82 ? 1 - (v - 0.82) / 0.18 : 1.0;
    final left = size.width * 0.18, right = size.width * 0.82;
    for (var i = 0; i < n; i++) {
      final appear = i / n * 0.7;
      if (v < appear) break;
      final k = ((v - appear) / 0.08).clamp(0.0, 1.0); // 찍히는 순간 살짝 커졌다 자리잡음
      final pop = 1 + 0.25 * math.sin(k * math.pi);
      final x = left + (right - left) * i / (n - 1);
      final y = groundY - u * (i.isEven ? 1.0 : 2.1);
      final isLast = i == ((v / 0.7) * n).floor().clamp(0, n - 1);
      final color = (isLast ? accent : main).withValues(alpha: k * fadeOut * 0.85);
      _footprint(canvas, Offset(x, y), u * pop, color, flip: i.isOdd);
    }
  }

  void _footprint(Canvas canvas, Offset c, double u, Color color, {required bool flip}) {
    final paint = Paint()..color = color;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(math.pi / 2 + (flip ? 0.12 : -0.12)); // 오른쪽(진행 방향)을 향하게
    // 발볼 · 뒤꿈치 · 발가락 셋 — 점 두 개보다 발자국으로 읽힌다
    canvas.drawOval(Rect.fromCenter(center: Offset(0, -u * 0.15), width: u * 0.95, height: u * 1.2), paint);
    canvas.drawOval(Rect.fromCenter(center: Offset(0, u * 0.85), width: u * 0.7, height: u * 0.7), paint);
    for (var k = 0; k < 3; k++) {
      final dx = (k - 1) * u * 0.32 + (flip ? -1 : 1) * u * 0.04;
      canvas.drawCircle(Offset(dx, -u * 0.98 + (k == 1 ? -u * 0.06 : 0)), u * 0.16, paint);
    }
    canvas.restore();
  }

  Paint _limb(Color c, double w) => Paint()
    ..color = c
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  void _poly(Canvas canvas, List<Offset> pts, Paint paint) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ActivityPainter old) =>
      old.tier != tier || old.main != main || old.accent != accent || old.ground != ground;
}
