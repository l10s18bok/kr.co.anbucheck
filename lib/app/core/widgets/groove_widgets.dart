import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// 볼록한 유리 알약이 튕기며 옮겨 가는 모양 — 하단 탭과 라이트/다크 스위치가 함께 쓴다(2026-12-23).
/// 스위치는 움푹 파인 홈 안에서, 하단 탭은 바탕 위에서 바로 움직인다.
///
/// 블러 필터 없이 그라데이션과 선으로만 그리고, 누른 직후에만 움직인다(저사양 안드로이드 부하 때문에
/// 늘 움직이는 장식은 두지 않는다).

/// 홈과 알약의 색
class GrooveTone {
  const GrooveTone({
    required this.track,
    required this.trackShade,
    required this.trackLip,
    required this.knob,
    required this.rim,
    required this.knobShadow,
    required this.line,
    this.water = const (Color(0x3D8CCBEF), Color(0x5C62ACE4)),
    this.waterShine = const Color(0xD9FFFFFF),
  });

  /// 홈 바닥(위 → 아래)
  final (Color, Color) track;

  /// 홈 위쪽 안에 지는 그늘
  final Color trackShade;

  /// 홈 아래 가장자리에 걸리는 빛
  final Color trackLip;

  /// 알약 면(위 → 아래)
  final (Color, Color) knob;

  /// 알약 테두리(위 → 아래)
  final (Color, Color) rim;
  final Color knobShadow;

  /// 칸 사이 선·홈의 세로줄
  final Color line;

  /// 알약 속 물(위 → 아래)과 수면의 빛. 빛이 null이면 물결선을 긋지 않는다(다크, 2026-12-23 사용자 결정).
  final (Color, Color) water;
  final Color? waterShine;

  static const light = GrooveTone(
    track: (Color(0xFFD9CEB6), Color(0xFFE9E1CE)),
    trackShade: Color(0x66806F4C),
    trackLip: Color(0xCCFFFFFF),
    knob: (Color(0xFFFFFDF7), Color(0xFFEDE5D3)),
    rim: (Color(0xFFFFFFFF), Color(0xFFC9BC9F)),
    knobShadow: Color(0x59705F3C),
    line: Color(0x80968766),
  );

  /// 무채색 바탕(설정 상단·대상자 메뉴) 위의 다크
  static const dark = GrooveTone(
    track: (Color(0xFF060607), Color(0xFF17171A)),
    trackShade: Color(0xB3050506),
    trackLip: Color(0x2EFFFFFF),
    knob: (Color(0xFF45454A), Color(0xFF1B1B1E)),
    rim: (Color(0x73FFFFFF), Color(0xB3FFFFFF)),
    knobShadow: Color(0x99050506),
    line: Color(0x2EFFFFFF),
  );

  /// 보호자 하단 탭(남색 바탕) 위의 다크
  static const navy = GrooveTone(
    track: (Color(0xFF080A15), Color(0xFF12162A)),
    trackShade: Color(0xB305060E),
    trackLip: Color(0x33AEB7E8),
    knob: (Color(0xFF3D4569), Color(0xFF1D2239)),
    rim: (Color(0x80C5CDF5), Color(0xB3C5CDF5)),
    knobShadow: Color(0x9905060E),
    line: Color(0x4D9AA2C8),
    water: (Color(0x2E2C9FAE), Color(0x471C6E93)),
    waterShine: null,
  );

  static GrooveTone lerp(GrooveTone a, GrooveTone b, double t) {
    Color one(Color x, Color y) => Color.lerp(x, y, t)!;
    (Color, Color) two((Color, Color) x, (Color, Color) y) => (one(x.$1, y.$1), one(x.$2, y.$2));
    return GrooveTone(
      track: two(a.track, b.track),
      trackShade: one(a.trackShade, b.trackShade),
      trackLip: one(a.trackLip, b.trackLip),
      knob: two(a.knob, b.knob),
      rim: two(a.rim, b.rim),
      knobShadow: one(a.knobShadow, b.knobShadow),
      line: one(a.line, b.line),
    );
  }

  void paintTrack(Canvas canvas, RRect shape) {
    canvas.drawRRect(shape, Paint()..shader = _down(track, shape));
    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(shape.outerRect.inflate(24))
        ..addRRect(shape.shift(const Offset(0, 3))),
      Paint()
        ..color = trackShade
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.restore();
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = _down((trackLip.withValues(alpha: 0), trackLip), shape),
    );
  }

  /// [behind]는 알약 속으로 비치는 무늬 — 면과 테두리 사이에 그린다.
  void paintKnob(Canvas canvas, RRect shape, {VoidCallback? behind}) {
    canvas.drawRRect(
      shape.shift(const Offset(0, 3)),
      Paint()
        ..color = knobShadow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawRRect(shape, Paint()..shader = _down(knob, shape));
    if (behind != null) {
      canvas.save();
      canvas.clipRRect(shape);
      behind();
      canvas.restore();
    }
    canvas.drawRRect(
      shape.deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = _down(rim, shape),
    );
  }

  static Shader _down((Color, Color) colors, RRect shape) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [colors.$1, colors.$2],
      ).createShader(shape.outerRect);
}

/// 알약의 자리(칸 번호, 소수) — 목적지를 지나쳤다가 되돌아오는 용수철로 움직인다.
class GrooveSlide {
  GrooveSlide(TickerProvider vsync, double at) : _at = AnimationController.unbounded(vsync: vsync, value: at);

  final AnimationController _at;

  Animation<double> get position => _at;

  /// 초당 옮겨 가는 칸 수
  double get speed => _at.isAnimating ? _at.velocity : 0;

  /// 먼 칸으로 가도 지나치는 거리가 칸의 1/6쯤으로 같게 감쇠를 정한다.
  void to(double target, {bool still = false}) {
    if (still) {
      _at.value = target;
      return;
    }
    final far = math.max((target - _at.value).abs(), 1.0);
    final decay = math.log(far / .17);
    _spring(target, decay / math.sqrt(math.pi * math.pi + decay * decay), 0);
  }

  /// 이미 고른 칸을 다시 눌렀을 때 — 제자리에서 한 번 흔들린다.
  void nudge({bool still = false}) {
    if (!still && !_at.isAnimating) _spring(_at.value, .35, 2.4);
  }

  void _spring(double target, double ratio, double velocity) => _at.animateWith(SpringSimulation(
        SpringDescription.withDampingRatio(mass: 1, stiffness: 300, ratio: ratio),
        _at.value,
        target,
        velocity,
        snapToEnd: true,
      ));

  /// 지금 알약의 모양. 빠를수록 옆으로 늘어나고, 홈 끝에 부딪히면 납작해졌다가 돌아온다.
  RRect knob(Size size, int count,
      {required double inset, double? insetY, required double radius, bool mirrored = false}) {
    final cell = (size.width - inset * 2) / count;
    final at = mirrored ? count - 1 - _at.value : _at.value;
    final stretch = (_at.velocity.abs() * .014).clamp(0.0, .18);
    final center = inset + (at + .5) * cell;
    final half = cell / 2 * (1 + stretch);
    final left = math.max(center - half, inset), right = math.min(center + half, size.width - inset);
    final squash = (1 - (right - left) / cell).clamp(0.0, .3);
    final height = (size.height - (insetY ?? inset) * 2) * (1 - stretch * .5 + squash * .22);
    return RRect.fromRectAndRadius(
      Rect.fromLTRB(left, (size.height - height) / 2, right, (size.height + height) / 2),
      Radius.circular(math.min(radius, height / 2)),
    );
  }

  void dispose() => _at.dispose();
}

/// 알약 안에 반쯤 찬 물 — 알약이 움직이는 힘에 반대쪽 벽을 타고 올랐다가 두세 번 크게 출렁이고 잔잔해진다.
/// 잔잔해지면 시계를 멈춘다(늘 움직이는 장식은 저사양 안드로이드에 부담이라 두지 않는다).
class KnobWater extends ChangeNotifier {
  KnobWater(TickerProvider vsync, this._slide) {
    _ticker = vsync.createTicker(_tick);
    _slide.position.addListener(_wake);
  }

  final GrooveSlide _slide;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _speed = 0;

  /// 수면의 출렁임(그릇 속 물의 첫째·둘째 흔들림)과 그 빠르기. 둘째는 더 빨리 흔들리고 먼저 가라앉는다.
  double _sway = 0, _swaySpeed = 0, _curl = 0, _curlSpeed = 0;

  static const _swing = 11.5, _damping = .3;

  void _wake() {
    if (_ticker.isActive || _slide.speed == 0) return;
    _last = Duration.zero;
    _speed = 0;
    _ticker.start();
  }

  void _tick(Duration now) {
    // 화면이 잠깐 멈췄다 이어져도 물이 튀지 않게 한 번에 나아가는 시간을 제한한다.
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 30);
    _last = now;
    if (dt == 0) return;
    final push = _slide.speed - _speed;
    _speed = _slide.speed;
    _swaySpeed += push * 2.3 - (_swing * _swing * _sway + 2 * _damping * _swing * _swaySpeed) * dt;
    _sway += _swaySpeed * dt;
    const fast = _swing * 1.73;
    _curlSpeed += push * .8 - (fast * fast * _curl + 2 * _damping * fast * _curlSpeed) * dt;
    _curl += _curlSpeed * dt;
    if (_speed == 0 && _sway.abs() < .02 && _swaySpeed.abs() < .2) {
      _sway = _swaySpeed = _curl = _curlSpeed = 0;
      _ticker.stop();
    }
    notifyListeners();
  }

  /// [flow]는 화면에서 칸 번호가 커지는 방향(아랍어처럼 뒤집힌 줄이면 -1).
  void paint(Canvas canvas, Rect box, (Color, Color) color, Color? shine, {required double flow}) {
    // 아무리 세게 흔들려도 알약 위아래 벽을 넘지 않게 눌러 준다.
    double soft(double v) => v / math.sqrt(1 + v * v);
    Path surface(double sway, double curl) {
      final a = -flow * soft(sway) * box.height * .46;
      final b = flow * soft(curl) * box.height * .16;
      final path = Path();
      const steps = 28;
      for (var i = 0; i <= steps; i++) {
        final u = (i / steps * 2 - 1) * math.pi / 2;
        final y = box.center.dy - a * math.sin(u) - b * math.sin(3 * u);
        i == 0 ? path.moveTo(box.left, y) : path.lineTo(box.left + box.width * i / steps, y);
      }
      return path;
    }

    Path filled(Path top) => Path.from(top)
      ..lineTo(box.right, box.bottom + 1)
      ..lineTo(box.left, box.bottom + 1)
      ..close();
    // 뒤쪽 수면은 조금 덜 흔들려 앞 수면과 어긋난다 — 물의 두께가 느껴진다.
    canvas.drawPath(
      filled(surface(_sway * .55, -_curl)),
      Paint()..color = color.$1.withValues(alpha: color.$1.a * .5),
    );
    final front = surface(_sway, _curl);
    canvas.drawPath(
      filled(front),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.$1, color.$2],
        ).createShader(Rect.fromLTRB(box.left, box.center.dy, box.right, box.bottom)),
    );
    if (shine == null) return;
    canvas.drawPath(
      front,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = shine,
    );
  }

  @override
  void dispose() {
    _slide.position.removeListener(_wake);
    _ticker.dispose();
    super.dispose();
  }
}

/// 화면 배율. 낮은 화면(작은 폰·눕힌 폴더블)에서 글자와 누르는 자리가 너무 작아지지 않게 한도를 둔다.
double get grooveUnit => 1.r.clamp(.86, 1.2).toDouble();

/// 라이트/다크 스위치 — 왼쪽 해, 오른쪽 달. 홈의 세로줄이 유리 알약 속에서 휘어 보인다.
class ThemeSwitch extends StatefulWidget {
  const ThemeSwitch({super.key, required this.isDark, this.onTap});

  final bool isDark;

  /// null이면 그림만(둘러싼 줄이 누름을 받는다)
  final VoidCallback? onTap;

  @override
  State<ThemeSwitch> createState() => _ThemeSwitchState();
}

class _ThemeSwitchState extends State<ThemeSwitch> with SingleTickerProviderStateMixin {
  late final _slide = GrooveSlide(this, widget.isDark ? 1 : 0);

  @override
  void didUpdateWidget(ThemeSwitch old) {
    super.didUpdateWidget(old);
    if (old.isDark != widget.isDark) {
      _slide.to(widget.isDark ? 1 : 0, still: MediaQuery.disableAnimationsOf(context));
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = Size(86 * grooveUnit, 38 * grooveUnit);
    final face = RepaintBoundary(
      child: CustomPaint(
        size: size,
        painter: _ThemeSwitchPainter(_slide),
        child: SizedBox.fromSize(
          size: size,
          child: AnimatedBuilder(
            animation: _slide.position,
            builder: (_, _) {
              final p = _slide.position.value.clamp(0.0, 1.0);
              return Row(
                textDirection: TextDirection.ltr,
                children: [
                  _icon(Icons.light_mode_rounded, 1 - p, const Color(0xFF1A1C1C), const Color(0xFF8A857D)),
                  _icon(Icons.dark_mode_rounded, p, const Color(0xFFF4F1EA), const Color(0xFF7D7159)),
                ],
              );
            },
          ),
        ),
      ),
    );
    if (widget.onTap == null) return ExcludeSemantics(child: face);
    return Semantics(
      toggled: widget.isDark,
      label: 'drawer_dark_mode'.tr,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.onTap,
        // 누르는 자리는 48 이상
        child: SizedBox(height: math.max(48, size.height), child: Center(widthFactor: 1, child: face)),
      ),
    );
  }

  Widget _icon(IconData icon, double chosen, Color on, Color off) => Expanded(
        child: Center(
          child: Transform.scale(
            scale: .88 + .12 * chosen,
            child: Icon(icon, size: 20 * grooveUnit, color: Color.lerp(off, on, chosen)),
          ),
        ),
      );
}

class _ThemeSwitchPainter extends CustomPainter {
  _ThemeSwitchPainter(this.slide) : super(repaint: slide.position);

  final GrooveSlide slide;

  @override
  void paint(Canvas canvas, Size size) {
    final tone = GrooveTone.lerp(GrooveTone.light, GrooveTone.dark, slide.position.value.clamp(0.0, 1.0));
    final track = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = tone.line.withValues(alpha: tone.line.a * .8);
    tone.paintTrack(canvas, track);
    canvas.save();
    canvas.clipRRect(track);
    final gap = size.width / 16;
    for (var x = gap; x < size.width; x += gap) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    canvas.restore();

    final knob = slide.knob(size, 2, inset: size.height * .09, radius: size.height);
    tone.paintKnob(canvas, knob, behind: () {
      final r = knob.outerRect;
      // 가운데 줄은 거의 곧고, 양 끝으로 갈수록 둥근 유리를 따라 휜다.
      for (final u in const [-.84, -.62, -.36, 0.0, .36, .62, .84]) {
        final bend = u * u * u * r.width * .2, reach = r.height * (.5 - .22 * u.abs());
        final x = r.center.dx + u * r.width / 2;
        canvas.drawPath(
          Path()
            ..moveTo(x - bend, r.center.dy - reach)
            ..quadraticBezierTo(x + bend * .8, r.center.dy, x - bend, r.center.dy + reach),
          line,
        );
      }
    });
  }

  @override
  bool shouldRepaint(_ThemeSwitchPainter old) => old.slide != slide;
}

/// 메뉴의 라이트/다크 줄 — 스위치가 옮겨 간 것을 보인 뒤 메뉴를 닫고 바꾼다(열린 채 바꾸면 화면이
/// 새로 그려지며 메뉴가 갑자기 사라진다).
class ThemeModeTile extends StatefulWidget {
  const ThemeModeTile({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<ThemeModeTile> createState() => _ThemeModeTileState();
}

class _ThemeModeTileState extends State<ThemeModeTile> {
  final _theme = Get.find<ThemeService>();
  late bool _isDark = _theme.isDarkMode.value;
  bool _changing = false;

  Future<void> _toggle() async {
    if (_changing) return;
    setState(() {
      _changing = true;
      _isDark = !_isDark;
    });
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (mounted) widget.onClose();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _theme.toggle();
    if (mounted) setState(() => _changing = false);
  }

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(Icons.brightness_6_rounded, size: 22.w, color: AppColors.onSurfaceVariant),
        title: Text((_isDark ? 'drawer_dark_mode' : 'drawer_light_mode').tr, style: AppTextTheme.bodyLarge()),
        trailing: ThemeSwitch(isDark: _isDark),
        onTap: _toggle,
      );
}

/// 하단 탭의 한 칸
class GrooveTab {
  const GrooveTab(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// 칸이 나란히 있고 고른 칸에 알약이 놓이는 탭 줄. 파인 홈 바탕은 두지 않는다(2026-12-23 사용자 결정)
class GrooveTabs extends StatefulWidget {
  const GrooveTabs({super.key, required this.tabs, required this.index, required this.onTap});

  final List<GrooveTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  State<GrooveTabs> createState() => _GrooveTabsState();
}

class _GrooveTabsState extends State<GrooveTabs> with TickerProviderStateMixin {
  /// 탭을 누르면 화면과 함께 이 위젯도 새로 만들어진다 — 어느 칸에서 어느 칸으로 가는지 넘겨 주어
  /// 새 화면의 알약이 이전 칸에서 출발하게 한다.
  static (int, int)? _handedOver;

  late final GrooveSlide _slide;
  late final KnobWater _water;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final from = _handedOver?.$2 == widget.index ? _handedOver!.$1 : widget.index;
    _handedOver = null;
    _slide = GrooveSlide(this, from.toDouble());
    _water = KnobWater(this, _slide);
  }

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_slide.position.value != widget.index) _slide.to(widget.index.toDouble(), still: _still);
  }

  @override
  void didUpdateWidget(GrooveTabs old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _slide.to(widget.index.toDouble(), still: _still);
  }

  @override
  void dispose() {
    _water.dispose();
    _slide.dispose();
    super.dispose();
  }

  void _tap(int i) {
    if (i == widget.index) {
      _slide.nudge(still: _still);
    } else {
      _handedOver = (widget.index, i);
    }
    widget.onTap(i);
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final tone = dark ? GrooveTone.navy : GrooveTone.light;
    final names = MaterialLocalizations.of(context);
    return SizedBox(
      height: tabHeight,
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _TabKnobPainter(_slide, _water, tone, widget.tabs.length,
                  mirrored: Directionality.of(context) == TextDirection.rtl),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _inset),
            child: Row(
              children: [
                for (final (i, tab) in widget.tabs.indexed)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      selected: i == widget.index,
                      label: '${tab.label}\n${names.tabLabel(tabIndex: i + 1, tabCount: widget.tabs.length)}',
                      onTap: () => _tap(i),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onTap: () => _tap(i),
                        child: ExcludeSemantics(child: _face(i, tab)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static double get _unit => math.min(1, grooveUnit);

  Widget _face(int i, GrooveTab tab) => AnimatedBuilder(
        animation: _slide.position,
        builder: (_, _) {
          final chosen = (1 - (_slide.position.value - i).abs()).clamp(0.0, 1.0);
          final color = Color.lerp(GuardianPalette.navUnselected, GuardianPalette.navSelected, chosen)!;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: 11 * _unit),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.scale(scale: 1 + .1 * chosen, child: Icon(tab.icon, size: 22 * _unit, color: color)),
                SizedBox(height: 1 * _unit),
                // 탭 글자는 글자 크기 설정을 따르지 않는다(기본 하단 탭과 같다). 긴 번역은 칸에 맞춰 줄인다.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 12 * _unit,
                      height: 1.2,
                      fontWeight: i == widget.index ? FontWeight.w700 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
}

const _inset = 4.0;

/// 탭 줄의 높이 — 누르는 자리의 최소 크기. 화면 배율로 키우지 않는다(기본 하단 탭보다 높아지지 않게).
const tabHeight = 48.0;

/// 고른 칸 상자의 모퉁이 둥글기
const _knobRadius = 18.0;

class _TabKnobPainter extends CustomPainter {
  _TabKnobPainter(this.slide, this.water, this.tone, this.count, {required this.mirrored})
      : super(repaint: Listenable.merge([slide.position, water]));

  final GrooveSlide slide;
  final KnobWater water;
  final GrooveTone tone;
  final int count;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = (size.width - _inset * 2) / count;
    // 칸 사이 선 — 고른 칸의 양옆 선은 알약이 다가오면 사라진다.
    for (var i = 1; i < count; i++) {
      final away = ((slide.position.value - (i - .5)).abs() - .5).clamp(0.0, 1.0);
      final x = _inset + (mirrored ? count - i : i) * cell;
      canvas.drawLine(
        Offset(x, size.height * .34),
        Offset(x, size.height * .66),
        Paint()
          ..strokeWidth = 1
          ..color = tone.line.withValues(alpha: tone.line.a * away),
      );
    }
    final knob = slide.knob(size, count, inset: _inset, insetY: 0, radius: _knobRadius, mirrored: mirrored);
    tone.paintKnob(
      canvas,
      knob,
      behind: () => water.paint(canvas, knob.outerRect, tone.water, tone.waterShine, flow: mirrored ? -1 : 1),
    );
  }

  @override
  bool shouldRepaint(_TabKnobPainter old) =>
      old.slide != slide || old.tone != tone || old.count != count || old.mirrored != mirrored;
}
