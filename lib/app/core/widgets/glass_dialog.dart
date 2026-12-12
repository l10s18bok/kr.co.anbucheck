import 'dart:math' as math;
import 'dart:math' show Random;
import 'dart:ui' show ImageFilter, PointMode;

import 'package:flutter/cupertino.dart' show CupertinoThemeData, CupertinoTheme, showCupertinoModalPopup;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';

export 'package:anbucheck/app/core/widgets/glow_widgets.dart' show GlowTone;

/// 다이얼로그 뒤 배경을 어두운 단색 막 대신 블러 + 옅은 틴트(글래스)로 표시한다.
///
/// 디자인 시스템의 "플로팅 요소에 Glassmorphism". 다이얼로그 라우트의 barrierColor는 투명으로 두고
/// 이 위젯이 블러 층을 깐다 — 블러 층은 터치를 가로채지 않아(IgnorePointer) 바깥 탭으로 닫히는
/// 기존 동작(barrierDismissible)은 그대로다. 라우트의 페이드 전환에 같이 실려 부드럽게 나타난다.
/// 글래스 배경 위에 얹는 무늬.
/// · [aurora] 오로라 + 안부 물결 — 빛 덩어리가 천천히 떠다니고 가운데서 물결 고리가 퍼진다(2026-12-11부터 기본값)
/// · [cracks] 깨진 유리 금(이전 기본값)
/// · [plain] 블러·틴트만
enum GlassBackdropStyle { cracks, aurora, plain }

class GlassBackdrop extends StatefulWidget {
  const GlassBackdrop({super.key, required this.child, this.style = GlassBackdropStyle.aurora});

  final Widget child;
  final GlassBackdropStyle style;

  /// 지금 화면에 떠 있는 글래스 배경 수(다이얼로그·시트·스낵바 배경).
  ///
  /// iOS 배너 광고(AdMob)는 UIKit 플랫폼 뷰라 BackdropFilter 흐림이 먹지 않는다. 그래서 글래스가
  /// 배너 위에 겹치면 반투명 시트 너머로 배너 자리가 또렷한 사각형("박스 뒤의 박스")으로 비친다.
  /// [BannerAdWidget]이 이 값을 보고 0보다 크면 배너를 잠깐 숨긴다(자리는 유지).
  /// 글래스를 띄우는 곳이 여러 군데라 띄우는 함수가 아니라 이 위젯의 생성·해제로 센다.
  static final ValueNotifier<int> openCount = ValueNotifier<int>(0);

  @override
  State<GlassBackdrop> createState() => _GlassBackdropState();
}

class _GlassBackdropState extends State<GlassBackdrop> with SingleTickerProviderStateMixin {
  // 오로라 무늬만 쓰는 느린 시계(주기 12초 — 무늬 안의 모든 움직임이 이 주기의 정수 바퀴라 경계에서 튀지 않는다)
  AnimationController? _aurora;

  // initState·dispose는 프레임을 그리는 도중이라 여기서 바로 바꾸면 배너가 그 프레임 안에서
  // 다시 그려지려다 "빌드 중 setState" 오류가 난다 — 이번 프레임이 끝난 뒤에 반영한다.
  void _adjust(int delta) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final next = GlassBackdrop.openCount.value + delta;
      GlassBackdrop.openCount.value = next < 0 ? 0 : next;
    });
  }

  @override
  void initState() {
    super.initState();
    _adjust(1);
    if (widget.style == GlassBackdropStyle.aurora) {
      _aurora = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat();
    }
  }

  @override
  void dispose() {
    _aurora?.dispose();
    _adjust(-1);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _GlassBackdropLayer(style: widget.style, aurora: _aurora, child: widget.child);
}

class _GlassBackdropLayer extends StatelessWidget {
  const _GlassBackdropLayer({required this.child, this.style = GlassBackdropStyle.cracks, this.aurora});

  final Widget child;
  final GlassBackdropStyle style;
  final Animation<double>? aurora;

  /// 블러 세기·틴트 농도. 여기 숫자만 바꾸면 모든 다이얼로그에 반영된다.
  static const double blurSigma = 6; // 2026-12-11 14→6 — 뒤 화면이 더 비치게

  /// 표면 효과 — 알갱이(서리 유리) / 금(깨진 차 유리). 켜고 끄기만 하면 된다.
  static const bool showGrain = false;
  static const bool showCracks = true;
  static Color get tint =>
      AppColors.isDark ? Colors.black.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.03);

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: ColoredBox(
                color: tint,
                // 서리 낀 유리처럼 거친 표면 — 블러 위에 잔 알갱이(노이즈)를 깐다.
                child: RepaintBoundary(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (showGrain)
                        const CustomPaint(painter: _GrainPainter(), size: Size.infinite),
                      if (showCracks && style == GlassBackdropStyle.cracks)
                        const CustomPaint(painter: _CrackPainter(), size: Size.infinite),
                      if (style == GlassBackdropStyle.aurora && aurora != null)
                        CustomPaint(
                          painter: _AuroraPainter(aurora!, dark: AppColors.isDark),
                          size: Size.infinite,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// `Get.dialog` 대체 — 글래스 배경을 입힌다. 시그니처는 `Get.dialog`와 같게 유지.
class AppDialog {
  AppDialog._();

  static Future<T?> show<T>(
    Widget widget, {
    bool barrierDismissible = true,
    GlassBackdropStyle backdrop = GlassBackdropStyle.aurora,
  }) {
    return Get.dialog<T>(
      GlassBackdrop(style: backdrop, child: widget),
      barrierDismissible: barrierDismissible,
      barrierColor: Colors.transparent,
      // 블러 배경이 세이프 에리어(Duo 카메라·노치 쪽)까지 화면 전체를 덮어야 한다.
      useSafeArea: false,
    );
  }
}

/// 글래스 배경 위에 얹는 다이얼로그 카드(2026-12-11 새 디자인).
///
/// 라이트는 흰색→옅은 남보라, 다크는 깊은 남색 그라데이션 면. 1px 테두리 없이 둘레 빛으로만
/// 떠 보이게 한다(디자인 시스템). 나타날 때 살짝 작은 크기에서 튀어 오르며 커진다.
class GlassDialogCard extends StatefulWidget {
  const GlassDialogCard({
    super.key,
    required this.child,
    this.maxWidth = 420,
    this.forceLight = false,
    this.tone = GlowTone.neutral,
  });

  final Widget child;
  final double maxWidth;

  /// true면 다크 모드에서도 밝은 카드를 쓴다(글자색을 어두운 색으로 고정해 둔 화면용).
  final bool forceLight;

  /// 둘레 빛의 색.
  final GlowTone tone;

  @override
  State<GlassDialogCard> createState() => _GlassDialogCardState();
}

class _GlassDialogCardState extends State<GlassDialogCard> with SingleTickerProviderStateMixin {
  late final AnimationController _entry =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final darkCard = AppColors.isDark && !widget.forceLight;
    final radius = BorderRadius.circular(30);
    final scale = CurvedAnimation(parent: _entry, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(parent: _entry, curve: const Interval(0, 0.6, curve: Curves.easeOut));
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1).animate(scale),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: widget.maxWidth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                boxShadow: GlowPalette.cardGlow(dark: darkCard, tone: widget.tone),
              ),
              child: ClipRRect(
                borderRadius: radius,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: GlowPalette.card(dark: darkCard),
                      ),
                    ),
                    // 위쪽에 옅은 광택 — 면이 평평해 보이지 않게.
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.6, -1.1),
                          radius: 1.1,
                          colors: [
                            Colors.white.withValues(alpha: darkCard ? 0.07 : 0.55),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 고정 시드의 잔 알갱이를 흩뿌린다(매 프레임 바뀌지 않아 깜빡이지 않음). 밝은·어두운 점을 섞어
/// 라이트·다크 어디서나 질감이 보인다. 굵기·밀도·농도는 아래 상수만 조정.
class _GrainPainter extends CustomPainter {
  const _GrainPainter();

  static const double _density = 0.014; // 픽셀 대비 점 비율
  static const double _dotSize = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rnd = Random(7);
    final count = (size.width * size.height * _density).clamp(0, 90000).toInt();
    final light = <Offset>[];
    final dark = <Offset>[];
    for (var i = 0; i < count; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      (rnd.nextBool() ? light : dark).add(p);
    }
    canvas.drawPoints(
      PointMode.points,
      light,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = _dotSize
        ..strokeCap = StrokeCap.square,
    );
    canvas.drawPoints(
      PointMode.points,
      dark,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..strokeWidth = _dotSize
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(covariant _GrainPainter old) => false;
}

/// 오로라 + 안부 물결 — 깨진 유리를 대신할 배경 무늬(2026-12-11 시범, 업데이트 다이얼로그).
///
/// · 빛 덩어리 3개(민트·남색·연보라)가 화면 가장자리 쪽에서 천천히 원을 그리며 떠다닌다
/// · 화면 가운데(다이얼로그 뒤)에서 잔잔한 물결 고리 3개가 퍼져 나가며 사라진다 — 안부가 퍼지는 느낌
/// 블러·틴트 위에 얹는 옅은 무늬라 다이얼로그 글자를 해치지 않는다. 농도는 라이트/다크를 나눠 둔다.
class _AuroraPainter extends CustomPainter {
  _AuroraPainter(this.t, {required this.dark}) : super(repaint: t);

  final Animation<double> t;
  final bool dark;

  static const _mint = Color(0xFF70F5E2);
  static const _indigo = Color(0xFF5B6DC7);
  static const _lavender = Color(0xFFB9A6FF);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value * 2 * math.pi;
    final w = size.width, h = size.height;
    final r = math.max(w, h) * 0.55;
    final k = (dark ? 0.85 : 1.0) * 0.6; // 빛 덩어리 농도(2026-12-11 0.6배 — 뒤 화면이 더 비치게)
    // [색, 중심 x, 중심 y, 흔들림 폭 x, 흔들림 폭 y, 위상, 농도] — 위치는 화면 비율
    final blobs = <List<Object>>[
      [_mint, 0.12, 0.18, 0.10, 0.06, 0.0, 0.34],
      [_indigo, 0.92, 0.78, 0.08, 0.08, 2.1, 0.38],
      [_lavender, 0.80, 0.10, 0.07, 0.05, 4.2, 0.26],
    ];
    for (final b in blobs) {
      final color = b[0] as Color;
      final cx = (b[1] as double) * w + (b[3] as double) * w * math.sin(v + (b[5] as double));
      final cy = (b[2] as double) * h + (b[4] as double) * h * math.cos(v + (b[5] as double));
      final c = Offset(cx, cy);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            color.withValues(alpha: (b[6] as double) * k),
            color.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    // 가운데 물결 — 12초에 고리 하나가 끝까지 가는 속도로 4개(3초 간격)
    final center = Offset(w / 2, h / 2);
    final maxR = math.sqrt(w * w + h * h) * 0.55;
    for (var i = 0; i < 4; i++) {
      final p = (t.value * 2 + i / 4) % 1.0; // 12초에 2바퀴(정수)
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = (dark ? Colors.white : _indigo).withValues(alpha: (dark ? 0.20 : 0.26) * (1 - p) * math.min(1, p * 6));
      canvas.drawCircle(center, 60 + maxR * p, ring);
    }
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.dark != dark;
}

/// 깨진 차 유리 — 총알 자국 여러 곳. 각 충격점에서 금이 사방으로 뻗고, 둘레를 도는 고리 금과
/// 곁가지가 붙는다. 한쪽으로 쏠리지 않게 대각선 두 곳에 놓았다. 고정 시드라 매번 같은 모양.
/// 흰 선 아래에 어두운 선을 살짝 어긋나게 깔아 갈라진 단면처럼 보인다.
class _CrackPainter extends CustomPainter {
  const _CrackPainter();

  static const int _radials = 15;
  static const List<double> _rings = [26, 62, 112, 180, 270, 390, 540, 740, 1000];

  /// 충격점들 — (가로 비율, 세로 비율, 금 크기 배율).
  static const List<(double, double, double)> _impacts = [
    (0.20, 0.24, 1.1), // 왼쪽 위
    (0.80, 0.78, 1.1), // 오른쪽 아래 (대각선)
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = Path();
    final centers = <Offset>[];
    var seed = 11;
    for (final (fx, fy, scale) in _impacts) {
      final c = Offset(size.width * fx, size.height * fy);
      centers.add(c);
      _addCluster(path, Random(seed++), c, scale);
    }

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // 그림자 선(살짝 어긋나게) → 흰 선
    canvas.save();
    canvas.translate(1.4, 1.4);
    canvas.drawPath(path, stroke..color = Colors.black.withValues(alpha: 0.14)..strokeWidth = 2.2);
    canvas.restore();
    canvas.drawPath(path, stroke..color = Colors.white.withValues(alpha: 0.35)..strokeWidth = 1.1);
    // 충격점(구멍 + 고리)
    for (final c in centers) {
      canvas.drawCircle(c, 6, Paint()..color = Colors.black.withValues(alpha: 0.35));
      canvas.drawCircle(c, 5, Paint()..color = Colors.white.withValues(alpha: 0.5));
      canvas.drawCircle(c, 9, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.4));
    }
  }

  void _addCluster(Path path, Random rnd, Offset center, double scale) {
    // 방사형 금: 각 가닥의 고리별 점. 중간에 끊기는 가닥도 있다.
    final pts = <List<Offset>>[];
    final base = <double>[];
    for (var i = 0; i < _radials; i++) {
      var a = i * 2 * math.pi / _radials + (rnd.nextDouble() - 0.5) * 0.28;
      base.add(a);
      final reach = 3 + rnd.nextInt(_rings.length - 2);
      final line = <Offset>[];
      for (var j = 0; j < reach; j++) {
        a += (rnd.nextDouble() - 0.5) * 0.16;
        final r = _rings[j] * scale * (0.92 + rnd.nextDouble() * 0.16);
        line.add(center + Offset(math.cos(a), math.sin(a)) * r);
      }
      pts.add(line);
    }

    for (final line in pts) {
      path.moveTo(center.dx, center.dy);
      for (final p in line) {
        path.lineTo(p.dx, p.dy);
      }
    }
    // 고리 금 — 이웃한 두 가닥의 같은 고리 점을 이어 거미줄 모양으로.
    for (var j = 0; j < 6; j++) {
      for (var i = 0; i < _radials; i++) {
        final k = (i + 1) % _radials;
        if (j >= pts[i].length || j >= pts[k].length) continue;
        if (rnd.nextDouble() > 0.72) continue;
        final a = pts[i][j];
        final b = pts[k][j];
        final mid = Offset.lerp(a, b, 0.5)! +
            Offset((rnd.nextDouble() - 0.5) * 10, (rnd.nextDouble() - 0.5) * 10);
        path
          ..moveTo(a.dx, a.dy)
          ..lineTo(mid.dx, mid.dy)
          ..lineTo(b.dx, b.dy);
      }
    }
    // 곁가지 — 방사 금에서 짧게 갈라진다.
    for (var i = 0; i < _radials; i++) {
      for (var j = 1; j < pts[i].length; j++) {
        if (rnd.nextDouble() > 0.38) continue;
        final p = pts[i][j];
        final dir = base[i] + (rnd.nextBool() ? 1 : -1) * (0.5 + rnd.nextDouble() * 0.6);
        final len = (40 + rnd.nextDouble() * 90) * scale;
        final mid = p + Offset(math.cos(dir), math.sin(dir)) * (len * 0.5) +
            Offset((rnd.nextDouble() - 0.5) * 8, (rnd.nextDouble() - 0.5) * 8);
        final end = p + Offset(math.cos(dir), math.sin(dir)) * len;
        path
          ..moveTo(p.dx, p.dy)
          ..lineTo(mid.dx, mid.dy)
          ..lineTo(end.dx, end.dy);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CrackPainter old) => false;
}

/// `AlertDialog` 대체 — 새 디자인 카드 + 같은 title/content/actions 구성. 호출부는 그대로 둔다.
///
/// 배치: 톤 배지 → 제목 → 내용(가운데 정렬) → **마지막 버튼은 그라데이션 알약(주 동작)**,
/// 나머지 버튼은 그 아래 옅은 글자 버튼. 호출부가 넘긴 `TextButton(child: Text(...))`에서 글자와
/// 눌림 동작만 꺼내 다시 그린다(그 모양이 아니면 받은 위젯을 그대로 둔다).
/// 주 버튼 글자가 붉은색으로 지정돼 있으면(탈퇴·삭제) 위험 톤으로 본다 — [tone]으로 직접 정할 수도 있다.
/// (`shape`는 받아서 무시한다.)
class GlassAlertDialog extends StatelessWidget {
  const GlassAlertDialog({
    super.key,
    this.title,
    this.content,
    this.actions,
    this.shape,
    this.tone,
    this.icon,
  });

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;
  final ShapeBorder? shape;

  /// 비우면 주 버튼 글자색으로 정한다(붉으면 위험, 아니면 일반).
  final GlowTone? tone;

  /// 배지 아이콘. 비우면 톤 기본값.
  final IconData? icon;

  static ({String label, VoidCallback? onPressed, Color? color})? _parse(Widget w) {
    if (w is! TextButton) return null;
    final child = w.child;
    if (child is! Text) return null;
    final label = child.data ?? child.textSpan?.toPlainText();
    if (label == null) return null;
    return (label: label, onPressed: w.onPressed, color: child.style?.color);
  }

  static bool _isReddish(Color? c) => c != null && c.r > 0.6 && c.g < 0.45 && c.b < 0.45;

  @override
  Widget build(BuildContext context) {
    final list = actions ?? const <Widget>[];
    final primary = list.isEmpty ? null : _parse(list.last);
    final t = tone ?? (_isReddish(primary?.color) ? GlowTone.danger : GlowTone.neutral);
    final badgeIcon = icon ??
        switch (t) {
          GlowTone.danger => Icons.warning_amber_rounded,
          GlowTone.success => Icons.check_rounded,
          GlowTone.neutral => Icons.notifications_active_rounded,
        };
    final secondary = list.isEmpty ? const <Widget>[] : list.sublist(0, list.length - 1);

    return GlassDialogCard(
      tone: t,
      child: DefaultTextStyle.merge(
        // 색을 따로 지정하지 않은 글자는 모드에 맞게(다크: 밝은 글자).
        style: TextStyle(color: GlassColors.title),
        textAlign: TextAlign.center,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: ToneBadge(tone: t, icon: badgeIcon, size: 56)),
              if (title != null)
                DefaultTextStyle.merge(
                  style: (Theme.of(context).textTheme.titleLarge ?? const TextStyle())
                      .copyWith(color: GlassColors.title, fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                  child: title!,
                ),
              if (title != null && content != null) const SizedBox(height: 12),
              if (content != null)
                Flexible(
                  child: SingleChildScrollView(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: GlassColors.body, height: 1.5),
                      // 본문은 모두 왼쪽 정렬(2026-12-12 사용자 결정) — 배지·제목만 가운데.
                      textAlign: TextAlign.start,
                      child: content!,
                    ),
                  ),
                ),
              if (list.isNotEmpty) ...[
                const SizedBox(height: 24),
                if (primary != null)
                  GlowPillButton(label: primary.label, onPressed: primary.onPressed, tone: t)
                else
                  Align(alignment: Alignment.centerRight, child: list.last),
                if (secondary.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      for (final w in secondary)
                        if (_parse(w) case final a?)
                          TextButton(
                            onPressed: a.onPressed,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(96, 48),
                              foregroundColor: GlassColors.body,
                              shape: const StadiumBorder(),
                            ),
                            child: Text(
                              a.label,
                              style: TextStyle(
                                color: GlassColors.body,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else
                          w,
                    ],
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 다이얼로그 안 글자색 — 라이트는 기존 어두운 색, 다크는 밝은 색. 하드코딩 색 대신 쓴다.
class GlassColors {
  GlassColors._();

  static Color get title => AppColors.isDark ? Colors.white : const Color(0xFF1A1C1C);
  static Color get body => AppColors.isDark ? const Color(0xFFD6D8DD) : const Color(0xFF3F4948);
  static Color get muted => AppColors.isDark ? const Color(0xFF9DA0A8) : const Color(0xFF9E9E9E);
  /// 글래스 테두리 — 라이트는 어두운 테두리, 다크는 밝은 테두리.
  static Color get border => AppColors.isDark
      ? Colors.white.withValues(alpha: 0.7)
      : Colors.black.withValues(alpha: 0.5);
  static const double borderWidth = 1.8;
  static Color get divider => AppColors.isDark ? const Color(0x33FFFFFF) : const Color(0xFFE0E0E0);
}

/// 아래에서 올라오는 시트(시간 선택 휠 등)용 글래스 카드 — 위쪽 두 모서리만 크게 둥글다.
class GlassSheet extends StatelessWidget {
  const GlassSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    const radius = BorderRadius.vertical(top: Radius.circular(28));
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border(
          top: BorderSide(color: GlassColors.border, width: GlassColors.borderWidth),
          left: BorderSide(color: GlassColors.border, width: GlassColors.borderWidth),
          right: BorderSide(color: GlassColors.border, width: GlassColors.borderWidth),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
              blurRadius: 40,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: ColoredBox(
              color: dark
                  ? const Color(0xFF24262B).withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.78),
              // 홈 인디케이터 영역까지 카드가 이어지도록 아래 여백을 더한다.
              child: Padding(
                padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `showCupertinoModalPopup` 대체 — 글래스 배경 + 글래스 시트. 시트 안 휠·글자가 모드에 맞게 보이도록
/// Cupertino 테마 밝기도 앱 모드에 맞춘다.
Future<T?> showGlassSheet<T>({required WidgetBuilder builder}) {
  return showCupertinoModalPopup<T>(
    context: Get.context!,
    barrierColor: Colors.transparent,
    builder: (ctx) => GlassBackdrop(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: CupertinoTheme(
          data: CupertinoThemeData(
            brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
          ),
          // ⚠️ Cupertino 팝업 경로에는 기본 글자 스타일이 없어, 시트 안 `Text`가 앱 기본 오류 스타일
          // (노란 이중 밑줄)을 물려받는다(시각 설정 창의 안내 문구·걸음수 공개 구역에서 확인, 2026-12-03).
          // Cupertino 테마 글자 스타일을 기본값으로 깔아 둔다 — 각 Text가 지정한 크기·색은 그대로 우선한다.
          child: Builder(
            builder: (themed) => DefaultTextStyle(
              style: CupertinoTheme.of(themed).textTheme.textStyle,
              child: GlassSheet(child: Builder(builder: builder)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// `showTimePicker` 대체(안드로이드 시간 선택) — 글래스 배경 + 세이프 에리어까지 덮음.
/// 기본 `showTimePicker`는 배경을 세이프 에리어 안쪽에만 그리고 배리어 색 외에는 꾸밀 수 없어,
/// `TimePickerDialog`를 직접 `showDialog`로 띄운다. [builder]는 기존처럼 다이얼로그를 감싼다(12/24시간제 등).
Future<TimeOfDay?> showGlassTimePicker({
  required TimeOfDay initialTime,
  String? helpText,
  TransitionBuilder? builder,
}) {
  return showDialog<TimeOfDay>(
    context: Get.context!,
    barrierColor: Colors.transparent,
    useSafeArea: false,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      // 다른 글래스 다이얼로그와 같은 큰 모서리 + 모드별 테두리(라이트 어두운 선 / 다크 밝은 선).
      final Widget dialog = Theme(
        data: theme.copyWith(
          timePickerTheme: theme.timePickerTheme.copyWith(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
              side: BorderSide(color: GlassColors.border, width: GlassColors.borderWidth),
            ),
          ),
        ),
        child: TimePickerDialog(initialTime: initialTime, helpText: helpText),
      );
      return GlassBackdrop(
        child: builder == null ? dialog : builder(ctx, dialog),
      );
    },
  );
}
