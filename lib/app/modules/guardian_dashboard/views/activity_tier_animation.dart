import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';

/// 걸음수 비공개 대상자 카드의 그래프 자리에 그리는 활동량 애니메이션.
///
/// 등급([ActivityTier])마다 작은 장면이 하나씩 있다 — 숫자 없이도 활동량이 한눈에 읽히게:
/// · 아주 활동적 → 들썩이며 달리는 사람 + 뒤로 날리는 땀방울·먼지 + 구름·나무가 겹겹이 지나감(원근)
/// · 활동적     → 걷는 사람 + 웃는 해 + 날갯짓하는 새 + 길가 꽃이 흘러감
/// · 운동 필요   → 요가 매트 위 기지개, 끝까지 뻗으면 손끝이 반짝이고 옆 새싹이 꽃봉오리를 피움
///                 (다그치지 않고 권하는 톤 — 졸음·"z" 같은 표현은 '반응 없음'으로 읽힐 수 있어 쓰지 않는다)
/// · 수집 중     → 발자국이 하나씩 찍히고 모래시계가 흘렀다 뒤집힘(데이터를 모으는 중)
///                 (돋보기는 '걸음수를 들여다본다'로 읽혀 비공개 의미와 충돌하므로 쓰지 않는다)
///
/// 색은 걸음수 막대 차트와 같은 체계다(라이트 남색 / 다크 형광 초록 + 주황 강조). 배경 소품은
/// 낮은 투명도로 그려 사람이 늘 가장 먼저 읽히게 한다.
///
/// **반복 이음매**: 한 주기(컨트롤러 1회) 안에 걸음 여러 번이 들어가고(달리기 12, 걷기 8, 기지개 2),
/// 움직이는 소품은 한 주기에 자기 반복 간격의 정수배만큼만 이동한다 — 주기가 다시 시작돼도 튀지 않는다.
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

  /// 등급별 한 주기 길이 = 걸음(동작) 한 번 길이 × [_cyclesOf].
  /// 달리기 0.7초 × 12, 걷기 1.2초 × 8, 기지개 2.8초 × 2, 발자국 3.6초 × 1.
  static Duration _periodOf(ActivityTier t) => switch (t) {
        ActivityTier.veryActive => const Duration(milliseconds: 8400),
        ActivityTier.active => const Duration(milliseconds: 9600),
        ActivityTier.needsExercise => const Duration(milliseconds: 5600),
        ActivityTier.collecting => const Duration(milliseconds: 3600),
      };

  /// 정지 그림으로 쓸 주기 위치 — 달리기·걷기는 팔다리가 벌어진 순간(걸음 위상 0.3, 새·구름이 화면 안),
  /// 기지개는 팔을 끝까지 뻗고 반짝이는 순간, 발자국은 6개가 모두 찍힌 순간(0.82부터 사라짐).
  static double _stillValueOf(ActivityTier t) => switch (t) {
        ActivityTier.veryActive => (5 + 0.3) / 12,
        ActivityTier.active => (3 + 0.3) / 8,
        ActivityTier.needsExercise => 0.25,
        ActivityTier.collecting => 0.75,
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
      _ctrl.value = _stillValueOf(widget.tier);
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
            dark: dark,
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
  final bool dark;

  _ActivityPainter({
    required this.tier,
    required this.t,
    required this.main,
    required this.accent,
    required this.ground,
    required this.dark,
  }) : super(repaint: t);

  /// 한 주기 안의 걸음(동작) 수 — [_ActivityTierAnimationState._periodOf]와 짝.
  int get _cycles => switch (tier) {
        ActivityTier.veryActive => 12,
        ActivityTier.active => 8,
        ActivityTier.needsExercise => 2,
        ActivityTier.collecting => 1,
      };

  /// 주기 전체 진행(0~1) — 배경 소품용.
  double get _v => t.value;

  /// 걸음(동작) 하나 안의 진행(0~1) — 팔다리·먼지·땅 점선용.
  double get _p => (t.value * _cycles) % 1.0;

  /// 배경 소품 색 — 사람보다 훨씬 옅게.
  Color _soft(double a) => main.withValues(alpha: a);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // 바로 위 "활동량 : …" 줄을 침범하지 않도록 영역 밖은 그리지 않는다.
    canvas.clipRect(Offset.zero & size);
    final groundY = size.height * 0.88;
    // 사람 키 = 영역 높이의 72% — 카드 높이가 기기마다 달라도 비율로 맞춘다.
    final u = size.height * 0.72 / 7.4;
    switch (tier) {
      case ActivityTier.veryActive:
        _paintClouds(canvas, size, u, laps: 1);
        _paintTrees(canvas, size, groundY, u);
        _paintGround(canvas, size, groundY, speed: 2);
        _paintStrider(canvas, size, groundY, u, run: true);
      case ActivityTier.active:
        _paintClouds(canvas, size, u, laps: 1);
        _paintSun(canvas, size, u);
        _paintBirds(canvas, size, u);
        _paintGround(canvas, size, groundY, speed: 1);
        _paintFlowers(canvas, size, groundY, u);
        _paintStrider(canvas, size, groundY, u, run: false);
      case ActivityTier.needsExercise:
        _paintGround(canvas, size, groundY, speed: 0);
        _paintStretcher(canvas, size, groundY, u);
      case ActivityTier.collecting:
        _paintGround(canvas, size, groundY, speed: 0, faint: true);
        _paintFootprints(canvas, size, groundY, u);
        _paintHourglass(canvas, size, groundY, u);
    }
  }

  // ── 땅: 둥근 끝의 점선이 왼쪽으로 흐른다(speed 0이면 멈춤) ──────────────────
  static const double _dashPeriod = 24; // 점선 14 + 간격 10

  void _paintGround(Canvas canvas, Size size, double y,
      {required int speed, bool faint = false}) {
    final paint = Paint()
      ..color = faint ? ground.withValues(alpha: ground.a * 0.6) : ground
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    const dash = 14.0;
    // 걸음 한 번에 정확히 간격 × speed만큼 이동 → 이음매 없이 반복된다.
    final shift = (_p * _dashPeriod * speed) % _dashPeriod;
    final left = size.width * 0.06, right = size.width * 0.94;
    for (double x = left - shift; x < right; x += _dashPeriod) {
      final a = math.max(x, left), b = math.min(x + dash, right);
      if (b > a) canvas.drawLine(Offset(a, y), Offset(b, y), paint);
    }
  }

  // ── 구름: 동그라미 셋을 겹친 뭉게구름이 천천히 왼쪽으로 ─────────────────────
  void _paintClouds(Canvas canvas, Size size, double u, {required int laps}) {
    final paint = Paint()..color = _soft(dark ? 0.16 : 0.10);
    final cw = u * 3.0; // 구름 폭
    final span = size.width + cw; // 화면 밖까지 포함한 반복 간격 — 한 주기에 이 간격의 정수배(laps)만큼 이동
    for (final (offset, yr, scale) in [(0.15, 0.20, 1.0), (0.65, 0.32, 0.75)]) {
      final x = size.width + cw / 2 - ((_v * laps + offset) % 1.0) * span;
      final c = Offset(x, size.height * yr);
      final r = u * 0.55 * scale;
      canvas.drawCircle(c + Offset(-r * 1.1, r * 0.25), r * 0.8, paint);
      canvas.drawCircle(c, r, paint);
      canvas.drawCircle(c + Offset(r * 1.1, r * 0.3), r * 0.7, paint);
    }
  }

  // ── 나무: 땅보다 느리게 지나가는 먼 나무(원근) ─────────────────────────────
  void _paintTrees(Canvas canvas, Size size, double groundY, double u) {
    // 땅 점선은 한 주기에 12걸음 × 48 = 576 이동. 나무는 그 절반(288) — 간격 144의 정수배라 이음매 없음.
    const gap = 144.0, travel = 288.0;
    final shift = (_v * travel) % gap;
    final trunk = Paint()
      ..color = _soft(dark ? 0.22 : 0.14)
      ..strokeWidth = u * 0.22
      ..strokeCap = StrokeCap.round;
    final crown = Paint()..color = _soft(dark ? 0.18 : 0.11);
    for (double x = -shift; x < size.width + gap; x += gap) {
      final base = Offset(x, groundY - u * 0.1);
      canvas.drawLine(base, base + Offset(0, -u * 1.3), trunk);
      canvas.drawCircle(base + Offset(0, -u * 1.75), u * 0.75, crown);
      // 사이사이 낮은 덤불
      final bush = Offset(x + gap / 2, groundY - u * 0.3);
      canvas.drawCircle(bush, u * 0.38, crown);
      canvas.drawCircle(bush + Offset(u * 0.4, u * 0.08), u * 0.28, crown);
    }
  }

  // ── 꽃: 땅과 같은 속도로 흐르는 길가 꽃(줄기 + 꽃잎 4 + 노란 가운데) ────────────
  void _paintFlowers(Canvas canvas, Size size, double groundY, double u) {
    // 땅 점선은 한 주기에 8걸음 × 24 = 192 이동 — 꽃 간격 96의 정수배.
    const gap = 96.0, travel = 192.0;
    final shift = (_v * travel) % gap;
    final stem = Paint()
      ..color = _soft(dark ? 0.35 : 0.25)
      ..strokeWidth = u * 0.12
      ..strokeCap = StrokeCap.round;
    final petal = Paint()..color = accent.withValues(alpha: 0.55);
    final center = Paint()..color = const Color(0xFFFFD54F);
    final left = size.width * 0.06, right = size.width * 0.94;
    for (double x = left - shift + gap * 0.3; x < right; x += gap) {
      if (x < left) continue;
      final top = Offset(x, groundY - u * 0.75);
      canvas.drawLine(Offset(x, groundY - u * 0.05), top, stem);
      for (var k = 0; k < 4; k++) {
        final a = k * math.pi / 2 + math.pi / 4;
        canvas.drawCircle(top + Offset(math.cos(a), math.sin(a)) * (u * 0.2), u * 0.15, petal);
      }
      canvas.drawCircle(top, u * 0.11, center);
    }
  }

  // ── 걷기·달리기(옆모습): 발이 늘 땅에 닿도록 골반 높이를 매 프레임 맞춘다 ─────────
  void _paintStrider(Canvas canvas, Size size, double groundY, double u,
      {required bool run}) {
    final p = _p * 2 * math.pi;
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
    // 달리기는 한 걸음에 두 번 공중에 뜬다(양발) — 몸 전체가 살짝 들썩인다.
    final bounce = run ? u * 0.28 * math.pow(math.sin(p * 2).abs(), 1.5) : u * 0.06 * math.sin(p * 2).abs();
    final hip = Offset(cx, groundY - lowest - u * 0.12 - bounce);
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

    if (run) {
      // 발이 땅을 차는 순간 뒤로 흩어지는 먼지 두 점(주황) — 한 걸음에 두 번(양발)
      final kick = (_p * 2) % 1.0;
      if (kick < 0.45) {
        final k = kick / 0.45;
        final dust = Paint()..color = accent.withValues(alpha: (1 - k) * 0.8);
        final base = Offset(cx - u * 0.6, groundY - u * 0.25);
        canvas.drawCircle(base + Offset(-k * u * 2.2, -k * u * 0.7), u * 0.22 * (1 - k * 0.5), dust);
        canvas.drawCircle(base + Offset(-k * u * 1.4, -k * u * 1.2), u * 0.16 * (1 - k * 0.5), dust);
      }
      // 땀방울 — 두 걸음마다 하나씩 머리 뒤에서 포물선을 그리며 날아간다(한 주기 6방울)
      final q = (_v * 6) % 1.0;
      if (q < 0.6) {
        final k = q / 0.6;
        final drop = head +
            Offset(-u * 0.55 - k * u * 2.0, -u * 0.35 - math.sin(k * math.pi) * u * 0.9 + k * u * 0.9);
        _drop(canvas, drop, u * 0.2, const Color(0xFF4FC3F7).withValues(alpha: (1 - k) * 0.9));
      }
    }
  }

  void _paintSpeedLines(Canvas canvas, Offset shoulder, Offset hip, double u) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = u * 0.32;
    for (var i = 0; i < 3; i++) {
      // 선마다 위상을 어긋나게 해 번갈아 늘었다 줄어든다
      final ph = (_p + i / 3) % 1.0;
      final len = u * (1.6 + 1.6 * math.sin(ph * math.pi));
      final y = shoulder.dy + (hip.dy - shoulder.dy) * (0.15 + i * 0.35);
      final x0 = hip.dx - u * (1.8 + (i == 1 ? 0.5 : 0));
      paint.color = accent.withValues(alpha: 0.35 + 0.45 * math.sin(ph * math.pi));
      canvas.drawLine(Offset(x0, y), Offset(x0 - len, y), paint);
    }
  }

  // ── 웃는 해: 빛살이 한 주기에 한 바퀴 돌고, 가끔 한쪽 눈을 찡긋 ──────────────
  void _paintSun(Canvas canvas, Size size, double u) {
    final c = Offset(size.width * 0.82, size.height * 0.27);
    final r = u * 0.85;
    final ray = Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..strokeWidth = u * 0.22
      ..strokeCap = StrokeCap.round;
    final rot = _v * 2 * math.pi; // 한 주기에 정확히 한 바퀴
    for (var i = 0; i < 8; i++) {
      final a = rot + i * math.pi / 4;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * (r * 1.4), c + d * (r * 1.85), ray);
    }
    canvas.drawCircle(c, r, Paint()..color = accent.withValues(alpha: 0.92));
    // 얼굴 — 다크 모드에서도 해 위에서 읽히는 진한 갈색
    final face = Paint()
      ..color = const Color(0xFF6D3A12)
      ..strokeWidth = u * 0.11
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final eyeY = c.dy - r * 0.18;
    // 한 주기 끝 무렵 잠깐 찡긋(오른쪽 눈이 선으로)
    final wink = _v > 0.9 && _v < 0.96;
    canvas.drawCircle(Offset(c.dx - r * 0.33, eyeY), u * 0.09, Paint()..color = face.color);
    if (wink) {
      canvas.drawLine(Offset(c.dx + r * 0.2, eyeY), Offset(c.dx + r * 0.46, eyeY), face);
    } else {
      canvas.drawCircle(Offset(c.dx + r * 0.33, eyeY), u * 0.09, Paint()..color = face.color);
    }
    canvas.drawArc(
      Rect.fromCenter(center: Offset(c.dx, c.dy + r * 0.05), width: r * 0.9, height: r * 0.75),
      0.25 * math.pi,
      0.5 * math.pi,
      false,
      face,
    );
  }

  // ── 새: 두 마리가 날갯짓하며 오른쪽에서 왼쪽으로 한 주기에 한 번 지나간다 ─────────
  void _paintBirds(Canvas canvas, Size size, double u) {
    final paint = Paint()
      ..color = _soft(dark ? 0.55 : 0.45)
      ..strokeWidth = u * 0.14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final span = size.width + u * 6; // 양쪽 화면 밖에서 시작·끝 → 주기 이음매가 보이지 않는다
    for (final (lag, yr, scale) in [(0.0, 0.17, 1.0), (0.06, 0.25, 0.8)]) {
      final x = size.width + u * 3 - ((_v - lag) % 1.0) * span;
      final y = size.height * yr + math.sin(_v * 2 * math.pi * 3 + lag * 20) * u * 0.15;
      final flap = math.sin(_v * 2 * math.pi * 30 + lag * 10); // -1~1, 한 주기에 정수 번
      final wing = u * 0.55 * scale;
      final c = Offset(x, y);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - wing, c.dy - wing * 0.45 * flap)
          ..quadraticBezierTo(c.dx - wing * 0.45, c.dy - wing * 0.5 * flap - wing * 0.15, c.dx, c.dy)
          ..quadraticBezierTo(c.dx + wing * 0.45, c.dy - wing * 0.5 * flap - wing * 0.15, c.dx + wing,
              c.dy - wing * 0.45 * flap),
        paint,
      );
    }
  }

  // ── 운동 필요(앞모습): 매트 위에서 팔을 옆에서 머리 위로 올렸다 내리는 기지개 ─────────
  void _paintStretcher(Canvas canvas, Size size, double groundY, double u) {
    final raw = (1 - math.cos(_p * 2 * math.pi)) / 2; // 0→1→0
    final s = Curves.easeInOut.transform(raw);
    final cx = size.width * 0.5;
    final legLen = 3.4 * u;
    const spread = 0.17;
    final lift = s * u * 0.25; // 팔이 올라갈 때 발끝으로 살짝 선다

    // 요가 매트
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, groundY - u * 0.02), width: u * 4.6, height: u * 0.32),
        Radius.circular(u * 0.16),
      ),
      Paint()..color = accent.withValues(alpha: 0.28),
    );

    final hip = Offset(cx, groundY - u * 0.18 - legLen * math.cos(spread) - lift);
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
    final hands = <Offset>[];
    for (final dir in [-1.0, 1.0]) {
      final end = shoulder + Offset(dir * math.sin(armA), math.cos(armA)) * armLen;
      hands.add(end);
      canvas.drawLine(shoulder, end, body);
    }

    // 끝까지 뻗은 순간 손끝 바깥쪽에서 반짝임이 톡 터진다
    if (s > 0.8) {
      final k = (s - 0.8) / 0.2; // 0→1(정점)
      final sparkle = Paint()..color = accent.withValues(alpha: 0.9 * k);
      for (final (i, h) in hands.indexed) {
        final dir = i == 0 ? -1.0 : 1.0;
        _sparkle(canvas, h + Offset(dir * u * 0.9, u * 0.15), u * 0.42 * k, sparkle);
        _sparkle(canvas, h + Offset(dir * u * 0.45, u * 0.95), u * 0.26 * k, sparkle);
      }
    }

    // 오른쪽 새싹 — 잎이 살랑이고, 팔을 뻗을 때마다 꽃봉오리가 부풀었다 오므린다
    final sproutX = cx + u * 3.6;
    final stemTop = Offset(sproutX, groundY - u * 1.5);
    final green = dark ? const Color(0xFF66BB6A) : const Color(0xFF43A047);
    final stem = Paint()
      ..color = green
      ..strokeWidth = u * 0.16
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(sproutX, groundY - u * 0.05)
        ..quadraticBezierTo(sproutX - u * 0.25, groundY - u * 0.8, stemTop.dx, stemTop.dy),
      stem,
    );
    final sway = math.sin(_v * 2 * math.pi * 4) * 0.18;
    final leaf = Paint()..color = green.withValues(alpha: 0.9);
    for (final dir in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(sproutX - u * 0.12, groundY - u * 0.75);
      canvas.rotate(dir * (0.9 + sway * dir));
      canvas.drawOval(Rect.fromLTWH(-u * 0.13, -u * 0.62, u * 0.26, u * 0.6), leaf);
      canvas.restore();
    }
    final bud = u * (0.16 + 0.22 * s);
    for (var k = 0; k < 5; k++) {
      final a = -math.pi / 2 + k * 2 * math.pi / 5;
      canvas.drawCircle(stemTop + Offset(math.cos(a), math.sin(a)) * bud * 0.75, bud * 0.55,
          Paint()..color = accent.withValues(alpha: 0.35 + 0.5 * s));
    }
    canvas.drawCircle(stemTop, bud * 0.5, Paint()..color = const Color(0xFFFFD54F));
  }

  // ── 수집 중: 발자국이 왼쪽부터 하나씩 찍혔다가 주기 끝에 함께 사라진다 ─────────
  void _paintFootprints(Canvas canvas, Size size, double groundY, double u) {
    const n = 6;
    final v = _v;
    final fadeOut = v > 0.82 ? 1 - (v - 0.82) / 0.18 : 1.0;
    final left = size.width * 0.14, right = size.width * 0.72;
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

  // ── 모래시계: 발자국이 찍히는 동안 모래가 흐르고, 사라질 때 한 바퀴 뒤집힌다 ─────────
  void _paintHourglass(Canvas canvas, Size size, double groundY, double u) {
    final v = _v;
    final c = Offset(size.width * 0.86, groundY - u * 2.0);
    final h = u * 1.7, w = u * 1.1;
    // 0~0.82: 모래가 위에서 아래로. 0.82~1: 180° 뒤집기(뒤집으면 다시 위가 가득 — 처음과 같은 모습)
    final flowT = (v / 0.82).clamp(0.0, 1.0);
    final flip = v > 0.82 ? Curves.easeInOut.transform((v - 0.82) / 0.18) : 0.0;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(flip * math.pi);

    final frame = Paint()
      ..color = _soft(dark ? 0.75 : 0.6)
      ..strokeWidth = u * 0.14
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final sand = Paint()..color = accent.withValues(alpha: 0.85);
    final hw = w / 2, hh = h / 2, neck = u * 0.08;

    // 위 모래(남은 양만큼, 목 쪽으로 줄어든 삼각형)
    final top = 1 - flowT;
    if (top > 0.01) {
      final y0 = -hh * 0.82 * top; // 모래 윗면
      final half = hw * 0.82 * top;
      canvas.drawPath(
        Path()
          ..moveTo(-half, y0)
          ..lineTo(half, y0)
          ..lineTo(neck, -u * 0.05)
          ..lineTo(-neck, -u * 0.05)
          ..close(),
        sand,
      );
    }
    // 아래 모래(쌓인 양만큼 차오르는 사다리꼴). 가득 찼을 때(flowT=1) 모양이 '위 모래 가득'을 180° 돌린
    // 모양과 정확히 같아야 뒤집기가 끝나고 주기가 다시 시작될 때 튀지 않는다.
    if (flowT > 0.01) {
      final yTop = hh * 0.82 - (hh * 0.82 - u * 0.05) * flowT;
      final xTop = hw * 0.82 + (neck - hw * 0.82) * flowT;
      canvas.drawPath(
        Path()
          ..moveTo(-hw * 0.82, hh * 0.82)
          ..lineTo(hw * 0.82, hh * 0.82)
          ..lineTo(xTop, yTop)
          ..lineTo(-xTop, yTop)
          ..close(),
        sand,
      );
    }
    // 흐르는 모래 줄기(흐르는 동안만)
    if (flip == 0 && flowT < 1) {
      canvas.drawLine(Offset.zero, Offset(0, hh * 0.8 - hh * 0.6 * flowT),
          Paint()
            ..color = sand.color
            ..strokeWidth = u * 0.07);
    }
    // 유리 틀(두 삼각형) + 위아래 받침
    canvas.drawPath(
      Path()
        ..moveTo(-hw, -hh)
        ..lineTo(hw, -hh)
        ..lineTo(neck, 0)
        ..lineTo(hw, hh)
        ..lineTo(-hw, hh)
        ..lineTo(-neck, 0)
        ..close(),
      frame,
    );
    final cap = Paint()
      ..color = frame.color
      ..strokeWidth = u * 0.24
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-hw * 1.2, -hh), Offset(hw * 1.2, -hh), cap);
    canvas.drawLine(Offset(-hw * 1.2, hh), Offset(hw * 1.2, hh), cap);
    canvas.restore();
  }

  // ── 그리기 도우미 ─────────────────────────────────────────────────────────
  /// 4갈래 반짝임(✦)
  void _sparkle(Canvas canvas, Offset c, double r, Paint paint) {
    if (r <= 0) return;
    final s = r * 0.28;
    canvas.drawPath(
      Path()
        ..moveTo(c.dx, c.dy - r)
        ..quadraticBezierTo(c.dx + s, c.dy - s, c.dx + r, c.dy)
        ..quadraticBezierTo(c.dx + s, c.dy + s, c.dx, c.dy + r)
        ..quadraticBezierTo(c.dx - s, c.dy + s, c.dx - r, c.dy)
        ..quadraticBezierTo(c.dx - s, c.dy - s, c.dx, c.dy - r)
        ..close(),
      paint,
    );
  }

  /// 물방울(위가 뾰족, 진행 반대 방향으로 기운 꼬리)
  void _drop(Canvas canvas, Offset c, double r, Color color) {
    final paint = Paint()..color = color;
    canvas.drawCircle(c, r, paint);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - r * 0.85, c.dy - r * 0.45)
        ..lineTo(c.dx + r * 0.9, c.dy - r * 1.9)
        ..lineTo(c.dx + r * 0.75, c.dy + r * 0.2)
        ..close(),
      paint,
    );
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
      old.tier != tier ||
      old.main != main ||
      old.accent != accent ||
      old.ground != ground ||
      old.dark != dark;
}
