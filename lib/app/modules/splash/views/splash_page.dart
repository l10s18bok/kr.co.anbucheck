import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/modules/splash/controllers/splash_controller.dart';

/// 스플래시 페이지 (2026-12-12 새 디자인)
///
/// 깊은 남색 바탕 위로 오로라 빛이 천천히 떠다니고, 가운데 앱 아이콘이 튀어나온다. 빛나는 심박 선이
/// 화면을 가로지르며 아이콘 양옆에서 박동을 그리고, 선이 아이콘을 지날 때 아이콘이 한 번 두근 뛴다
/// (물결 고리는 다이얼로그·스낵바 배경에서 쓰므로 스플래시는 안부 신호를 닮은 심박 선으로 구분했다). 브랜드명·부제·서비스 설명이 차례로 떠오르고, 아래에는 빛이 오가는
/// 가는 막대가 로딩을 알린다. 최소 표시 시간(컨트롤러 2초) 안에 등장 연출이 끝나도록 맞췄다.
///
/// 테마 서비스가 뜨기 전에 그려지므로 다크 모드와 무관하게 밝은 화면으로 고정한다.
/// 바탕 윗색은 네이티브 스플래시 색(pubspec `flutter_native_splash.color`)과 같아야 넘어갈 때 튀지 않는다.
class SplashPage extends GetWidget<SplashController> {
  const SplashPage({super.key});

  // 2026-12-12 어두운 바탕 + 핑크 네온 심박 선(이전: 연하늘 밝은 바탕)
  static const bgTop = Color(0xFF030409);
  static const bgBottom = Color(0xFF070914);

  @override
  Widget build(BuildContext context) {
    // 어두운 바탕이라 상태 표시줄 아이콘을 밝게.
    // 위에 다이얼로그(업데이트 안내)가 떠 있는 동안은 장면 애니메이션을 멈춘다 — 다이얼로그 뒤 흐림이
    // 움직이는 화면을 매 프레임 다시 흐리지 않게(저사양 폰 끊김 방지). 닫히면 이어서 움직인다.
    final isTop = ModalRoute.isCurrentOf(context) ?? true;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: bgTop,
        body: TickerMode(enabled: isTop, child: const _SplashScene()),
      ),
    );
  }
}

class _SplashScene extends StatefulWidget {
  const _SplashScene();

  @override
  State<_SplashScene> createState() => _SplashSceneState();
}

class _SplashSceneState extends State<_SplashScene> with TickerProviderStateMixin {
  // 등장 연출(한 번) / 물결·오로라·로딩 막대(반복)
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  // 심박 선이 화면을 한 번 가로지르는 주기
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  late final AnimationController _aurora =
      AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();

  // 모눈을 브랜드명 바로 위까지 내리기 위한 측정 — 브랜드명 위 빈 칸의 아래 끝 = 브랜드명 위치
  final _sceneKey = GlobalKey();
  final _gapKey = GlobalKey();
  double? _brandTop;

  void _measureBrandTop() {
    final scene = _sceneKey.currentContext?.findRenderObject() as RenderBox?;
    final gap = _gapKey.currentContext?.findRenderObject() as RenderBox?;
    if (scene == null || gap == null || !scene.hasSize || !gap.hasSize) return;
    final y = gap.localToGlobal(Offset(0, gap.size.height), ancestor: scene).dy;
    if (_brandTop == null || (_brandTop! - y).abs() > 0.5) setState(() => _brandTop = y);
  }

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    _pulse.dispose();
    _aurora.dispose();
    super.dispose();
  }

  /// [begin]~[end] 구간에서 0→1 로 떠오르는 글자(아래서 위로 + 페이드).
  Widget _rise(Widget child, double begin, double end) {
    final a = CurvedAnimation(parent: _intro, curve: Interval(begin, end, curve: Curves.easeOutCubic));
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, 18 * (1 - a.value)), child: c),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 세로 크기는 `.r`(폭·높이 배율 중 작은 쪽)로 잡는다 — 세로 폰에서는 `.w`와 같고, 폭만 넓고 세로가 짧은
    // 창(폴더블 접은 가로 728×423)에서는 `.w`가 약 1.9배로 커져 위쪽 빈 블록만으로 세로를 다 써서 Column이
    // 79px 넘쳤다(2026-12-12 Fold8 실측).
    // 그래도 세로가 짧은 창(SafeArea 안 640 미만)은 위쪽 블록·심박 선 높이를 세로에 비례해 줄인다 — 일반 폰은 1.
    final mq = MediaQuery.of(context);
    final usableH = mq.size.height - mq.padding.vertical;
    final k = (usableH / 640).clamp(0.5, 1.0);
    final lineHeight = 110.r * k; // 심박 선 영역 — 아래 가장자리가 곧 기준선
    final topBlock = (220.r + 8.h) * k; // 예전 아이콘 블록(220) + 간격(8) — 브랜드명 위치 유지
    final gridTop = topBlock - lineHeight - 14.r;
    // 모눈 아래 끝 = 브랜드명보다 36.r 위(측정 전 첫 프레임은 심박 선 아래 조금까지)
    final gridBottom = (_brandTop ?? topBlock + 64.r) - 36.r;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureBrandTop();
    });

    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [SplashPage.bgTop, SplashPage.bgBottom],
            ),
          ),
        ),
        // 떠다니는 오로라 빛
        RepaintBoundary(child: CustomPaint(painter: _AuroraPainter(_aurora))),
        SafeArea(
          child: Stack(
              key: _sceneKey,
              children: [
                // 심박 선 — 영역 아래 가장자리가 선의 기준선이다. 기준선을 Column 맨 위에서 [topBlock]
                // 아래에 둔다: 위·아래 Spacer가 같은 flex라 높이가 같으므로, 기준선 ↔ 브랜드명 간격이
                // 부제 ↔ 서비스 설명 간격과 정확히 같아지고 브랜드명 위치는 예전 그대로다.
                // 심박 선 뒤의 엷은 모눈(심전도 기록지 느낌) — 가장자리는 흐리게 사라진다.
                Positioned(
                  left: 0,
                  right: 0,
                  top: gridTop,
                  height: gridBottom - gridTop,
                  child: FadeTransition(
                    opacity: CurvedAnimation(parent: _intro, curve: const Interval(0, 0.4, curve: Curves.easeOut)),
                    child: RepaintBoundary(child: CustomPaint(painter: _EcgGridPainter(cell: 14.r))),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: topBlock - lineHeight,
                  height: lineHeight,
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _HeartPulsePainter(_pulse, _intro)),
                  ),
                ),
                Positioned.fill(
                  child: Column(
            children: [
              const Spacer(flex: 3),
              // 예전 아이콘 자리만큼 비워 둔다 — 브랜드명 위치를 그대로 지킨다.
              SizedBox(key: _gapKey, height: topBlock),
              _rise(
                Text(
                  'app_brand'.tr,
                  style: AppTextTheme.headlineLarge(color: const Color(0xFFFFD1EA)).copyWith(
                    // 심박 선과 같은 핑크 네온 — 은은한 빛만 두른다
                    shadows: const [Shadow(color: Color(0x99FF4FB0), blurRadius: 14)],
                  ),
                ),
                0.30,
                0.62,
              ),
              SizedBox(height: 12.h),
              _rise(
                _Tagline(text: 'app_tagline'.tr),
                0.45,
                0.78,
              ),
              const Spacer(flex: 3),
              _rise(
                Text(
                  'app_service_desc'.tr,
                  style: AppTextTheme.bodySmall(color: Colors.white.withValues(alpha: 0.55)),
                ),
                0.60,
                0.92,
              ),
              SizedBox(height: 16.h),
              _rise(_LoadingBar(loop: _loop), 0.60, 0.92),
              SizedBox(height: 48.h),
            ],
                ),
                ),
              ],
          ),
        ),
      ],
    );
  }
}

/// 화면을 가로지르는 핑크 네온 심박 선(미리 그려진 자국 없이 머리가 지나간 자리만 보인다). 빛나는 머리가 왼쪽에서 들어와 양옆에서 심전도 박동을 그리고,
/// 가운데에서는 선이 하트 모양을 한 바퀴 그린 뒤 오른쪽으로 빠져나간다(하트 아래 꼭짓점이 선 위에 놓인다).
/// 지나간 자리는 꼬리부터 옅어지고, 하트를 다 그린 순간 하트 안이 잠깐 은은하게 빛난다.
/// 부제 — 첫 줄은 시안 네온, 둘째 줄부터(한국어의 영문 괄호 줄)는 약간 어두운 노랑 네온.
class _Tagline extends StatelessWidget {
  const _Tagline({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final i = text.indexOf('\n');
    final first = i < 0 ? text : text.substring(0, i);
    final rest = i < 0 ? null : text.substring(i);
    return Text.rich(
      TextSpan(
        children: [
          // 네온: 밝은 글자색 + 같은 계열의 번지는 빛(가까운 빛·먼 빛 두 겹)
          TextSpan(
            text: first,
            style: AppTextTheme.bodyMedium(color: const Color(0xFFB8FBFF)).copyWith(
              shadows: const [
                Shadow(color: Color(0xCC00E5FF), blurRadius: 6),
                Shadow(color: Color(0x6600C8FF), blurRadius: 16),
              ],
            ),
          ),
          if (rest != null)
            TextSpan(
              text: rest,
              style: AppTextTheme.bodyMedium(color: const Color(0xFFF2CF5B)).copyWith(
                shadows: const [
                  Shadow(color: Color(0xB3E0A800), blurRadius: 6),
                  Shadow(color: Color(0x55C99000), blurRadius: 16),
                ],
              ),
            ),
        ],
      ),
      textAlign: TextAlign.center,
    );
  }
}

/// 심박 선 뒤 모눈 — 정사각 칸을 엷은 선으로 긋고, 위·아래·좌·우 가장자리는 투명하게 흐린다.
class _EcgGridPainter extends CustomPainter {
  _EcgGridPainter({required this.cell});

  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    final line = Paint()
      ..color = const Color(0xFFFFB8DE).withValues(alpha: 0.10)
      ..strokeWidth = 0.8;
    // 화면 가운데에서 칸이 대칭이 되도록 시작점을 맞춘다.
    final x0 = (size.width / 2) % cell;
    for (var x = x0; x <= size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = size.height % cell / 2; y <= size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    const fade = [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)];
    final vf = (cell * 2.2 / size.height).clamp(0.0, 0.3); // 위·아래 흐려지는 길이 ≈ 두 칸
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: fade,
          stops: [0, vf, 1 - vf, 1],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = const LinearGradient(colors: fade, stops: [0, 0.18, 0.82, 1]).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EcgGridPainter old) => old.cell != cell;
}

class _HeartPulsePainter extends CustomPainter {
  _HeartPulsePainter(this.pulse, this.intro) : super(repaint: Listenable.merge([pulse, intro]));

  final Animation<double> pulse;
  final Animation<double> intro;

  static const double _tail = 0.42; // 꼬리 길이(전체 경로 대비)

  // 크기별로 경로 점·누적 길이를 한 번만 만든다.
  static Size? _cachedSize;
  static List<Offset> _pts = const [];
  static List<double> _acc = const [];
  static double _heartStart = 0, _heartEnd = 0; // 하트 구간(누적 길이 비율)
  static Path _heartPath = Path();

  static double _beat(double u) {
    double g(double c, double w) => math.exp(-math.pow((u - c) / w, 2).toDouble());
    return 0.12 * g(-0.6, 0.09) - 0.16 * g(-0.13, 0.035) + 1.0 * g(0, 0.04) - 0.32 * g(0.1, 0.04) + 0.22 * g(0.48, 0.12);
  }

  static void _build(Size size) {
    final w = size.width;
    final amp = size.height * 0.36; // 박동 높이(2026-12-12 줄임)
    // 하트(고전 매개변수식): x = 16 sin³t, y = 13cos t − 5cos2t − 2cos3t − cos4t. t=π가 아래 꼭짓점.
    final s = w * 0.14 / 32; // 하트 폭 = 화면 폭의 14%(2026-12-12 줄임)
    final tipY = size.height; // 기준선 = 영역 아래 가장자리(아래로 꺾이는 박동은 영역 밖으로 그린다)
    final cx = w / 2;
    Offset heart(double t) {
      final x = 16 * math.pow(math.sin(t), 3);
      final y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t);
      return Offset(cx + s * x, tipY - s * (y + 17));
    }

    double baseY(double x) {
      double v = 0;
      for (final c in const [0.14, 0.86]) {
        final u = (x / w - c) / 0.1;
        if (u.abs() < 1) v += _beat(u);
      }
      return tipY - v * amp;
    }

    final pts = <Offset>[];
    for (double x = 0; x < cx; x += 2) {
      pts.add(Offset(x, baseY(x)));
    }
    final hs = pts.length;
    final heartPts = <Offset>[];
    for (var i = 0; i <= 240; i++) {
      heartPts.add(heart(math.pi + 2 * math.pi * i / 240));
    }
    pts.addAll(heartPts);
    final he = pts.length - 1;
    for (double x = cx + 2; x <= w; x += 2) {
      pts.add(Offset(x, baseY(x)));
    }

    final acc = <double>[0];
    for (var i = 1; i < pts.length; i++) {
      acc.add(acc.last + (pts[i] - pts[i - 1]).distance);
    }
    final total = acc.last;
    _pts = pts;
    _acc = acc.map((d) => d / total).toList();
    _heartStart = _acc[hs];
    _heartEnd = _acc[he];
    _heartPath = Path()..addPolygon(heartPts, true);
    _cachedSize = size;
  }

  /// 누적 길이 비율 [a]~[b] 구간의 경로. 구간 바로 앞·뒤 점까지 넣어 조각끼리 끊김 없이 이어진다
  /// (가파른 박동 구간은 점 사이가 멀어 앞뒤 점이 없으면 선이 비어 보인다).
  static Path _segment(double a, double b) {
    final path = Path();
    var i = 0;
    while (i < _acc.length && _acc[i] < a) {
      i++;
    }
    if (i > 0) i--;
    var started = false;
    for (; i < _pts.length; i++) {
      if (!started) {
        path.moveTo(_pts[i].dx, _pts[i].dy);
        started = true;
      } else {
        path.lineTo(_pts[i].dx, _pts[i].dy);
      }
      if (_acc[i] > b) break;
    }
    return path;
  }

  static Offset _pointAt(double f) {
    var lo = 0, hi = _acc.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_acc[mid] < f) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return _pts[lo];
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (_cachedSize != size) _build(size);
    final show = Curves.easeOut.transform((intro.value / 0.4).clamp(0.0, 1.0));
    if (show <= 0) return;
    // 핑크 네온 — 꼬리 진한 핑크 → 머리 밝은 핑크(이름은 예전 그대로 indigo=꼬리, mint=머리)
    const indigo = Color(0xFFFF2E93);
    const mint = Color(0xFFFFB8DE);

    // 머리 위치(경로 비율) — 화면 밖에서 들어와 꼬리까지 다 빠져나간다.
    final head = -0.05 + (1 + _tail + 0.05) * pulse.value;
    final a = math.max(0.0, head - _tail);
    final b = math.min(1.0, head);

    // 하트를 다 그린 순간 안이 잠깐 빛난다.
    final d = (head - _heartEnd) / 0.10;
    final fill = head > _heartStart ? math.exp(-d * d) : 0.0;
    if (fill > 0.01) {
      final bounds = _heartPath.getBounds();
      canvas.drawPath(
        _heartPath,
        Paint()
          ..shader = RadialGradient(
            colors: [const Color(0xFFFF8AD0).withValues(alpha: 0.45 * fill * show), indigo.withValues(alpha: 0.12 * fill * show)],
          ).createShader(bounds),
      );
    }

    if (b > a) {
      // 꼬리 → 머리로 갈수록 진해지고 인디고 → 민트로 바뀐다. 하트를 도는 동안에도 방향이 맞도록
      // 화면 좌표가 아니라 경로 위 거리로 색을 정한다(짧은 조각 여러 개로 나눠 그린다).
      // 번짐은 꼬리 전체를 한 번에(조각마다 그리면 이음매가 구슬처럼 진해진다).
      canvas.drawPath(
        _segment(math.max(a, head - _tail * 0.6), b),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
          ..color = const Color(0xFFFF4FB0).withValues(alpha: 0.65 * show),
      );
      const chunks = 36;
      final span = b - a;
      for (var k = 0; k < chunks; k++) {
        final f0 = a + span * k / chunks;
        final f1 = a + span * (k + 1) / chunks;
        final tt = (k + 1) / chunks; // 0 꼬리 → 1 머리
        // 꼬리 길이 전체 기준의 진하기(머리가 아직 덜 들어왔을 때 꼬리가 갑자기 진하지 않게)
        final fade = ((f1 - (head - _tail)) / _tail).clamp(0.0, 1.0);
        final color = Color.lerp(indigo, mint, tt)!;
        canvas.drawPath(
          _segment(f0, f1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.butt
            ..strokeJoin = StrokeJoin.round
            ..color = color.withValues(alpha: fade * show),
        );
      }
    }

    if (head >= 0 && head <= 1) {
      final p = _pointAt(head);
      canvas.drawCircle(
        p,
        10,
        Paint()
          ..color = const Color(0xFFFF4FB0).withValues(alpha: 0.9 * show)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(p, 4, Paint()..color = Colors.white.withValues(alpha: show));
    }
  }

  @override
  bool shouldRepaint(covariant _HeartPulsePainter old) => false;
}

/// 바탕의 오로라 — 민트·인디고·라벤더 빛 덩어리가 천천히 떠다닌다(다이얼로그 배경과 같은 결, 더 옅게).
class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  static const _blobs = [
    // 색, 중심 x, 중심 y, 진폭 x, 진폭 y, 위상, 농도
    (Color(0xFF2CC5A0), 0.15, 0.20, 0.10, 0.06, 0.0, 0.04),
    (Color(0xFF5B6DF0), 0.90, 0.72, 0.08, 0.08, 2.1, 0.05),
    (Color(0xFF8C6CF0), 0.78, 0.12, 0.07, 0.05, 4.2, 0.04),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final a = t.value * 2 * math.pi;
    final r = math.max(size.width, size.height) * 0.55;
    for (final b in _blobs) {
      final center = Offset(
        size.width * (b.$2 + b.$4 * math.sin(a + b.$6)),
        size.height * (b.$3 + b.$5 * math.cos(a + b.$6)),
      );
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [b.$1.withValues(alpha: b.$7), b.$1.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) => false;
}

/// 로딩 막대 — 가는 트랙 위로 그라데이션 빛이 좌우로 오간다.
class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.loop});

  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    final w = 120.w;
    return SizedBox(
      width: w,
      height: 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: ColoredBox(
          color: Colors.white.withValues(alpha: 0.12),
          child: AnimatedBuilder(
            animation: loop,
            builder: (_, _) {
              final p = (1 - math.cos(loop.value * 2 * math.pi)) / 2; // 0→1→0
              return Align(
                alignment: Alignment(-1 + 2 * p, 0),
                child: Container(
                  width: w * 0.38,
                  decoration: const BoxDecoration(
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                    gradient: LinearGradient(colors: [Color(0xFFB4BCFF), Color(0xFF7DFFEA)]),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
