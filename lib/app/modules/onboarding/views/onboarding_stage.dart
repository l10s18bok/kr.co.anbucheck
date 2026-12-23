import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';

/// 온보딩 소개 무대의 부품 — 두께 있는 폰, 화면 밖으로 떠오르는 위젯, 손가락, 하트, 이름표, 하늘.
///
/// 무대는 [stageSize] 좌표 하나로 그리고 화면의 그림 자리에 맞춰 통째로 줄인다. 그래서 폰·폴더블에서
/// 구도가 같다. 모든 부품은 시각 t만으로 모양이 정해진다 — 어느 때로 옮겨도 같은 그림이 나온다.
const stageSize = Size(340, 372);

/// [at]초부터 [len]초 동안 0 → 1
double k(double t, double at, double len, [Curve curve = Curves.easeInOutCubic]) =>
    curve.transform(((t - at) / len).clamp(0.0, 1.0));

double mix(double a, double b, double p) => a + (b - a) * p;

/// 3D 자리 — 무대 가운데에서 얼마나 떨어져 어느 쪽으로 기울었는가
class Pose {
  const Pose(this.x, this.y, {this.scale = 1, this.rx = 0, this.ry = 0, this.rz = 0});

  final double x, y, scale, rx, ry, rz;

  static Pose lerp(Pose a, Pose b, double p) => Pose(
        mix(a.x, b.x, p),
        mix(a.y, b.y, p),
        scale: mix(a.scale, b.scale, p),
        rx: mix(a.rx, b.rx, p),
        ry: mix(a.ry, b.ry, p),
        rz: mix(a.rz, b.rz, p),
      );

  Pose shifted({double dx = 0, double dy = 0, double dz = 0}) =>
      Pose(x + dx, y + dy, scale: scale, rx: rx, ry: ry, rz: rz + dz);

  Matrix4 get matrix => Matrix4.identity()
    ..setEntry(3, 2, .0016)
    ..rotateX(rx)
    ..rotateY(ry)
    ..rotateZ(rz)
    ..scaleByDouble(scale, scale, scale, 1);

  /// 물체 가운데에서 [local]만큼 떨어진 점이 무대 가운데에서 얼마나 떨어져 보이는가
  Offset point(Offset local) => MatrixUtils.transformPoint(matrix, local) + Offset(x, y);
}

/// 두 폰의 색 — 안부를 보내는 폰은 청록, 받는 폰은 남색(앱의 대상자·보호자 색과 같다)
enum PhoneRole {
  sender(Color(0xFF00897B), Color(0xFF00594F)),
  receiver(Color(0xFF4355B9), Color(0xFF28357D));

  const PhoneRole(this.color, this.side);

  final Color color, side;
}

/// 폰 화면의 좌표 — 실제 앱 화면을 이 크기로 그려 폰 안에 넣는다.
const screenSize = Size(300, 660);
const _phoneSize = Size(150, 318);
const _bezel = 5.0;
final _screenScale = (_phoneSize.width - _bezel * 2) / screenSize.width;

/// 폰 화면 속 자리([screenSize] 좌표)가 무대 가운데에서 얼마나 떨어져 보이는가
Offset onScreen(Pose phone, Offset at) => phone.point(Offset(
      (at.dx - screenSize.width / 2) * _screenScale,
      (at.dy - screenSize.height / 2) * _screenScale,
    ));

/// 무대 가운데에서 떨어진 자리에 놓는다. 크기는 [child]가 정한다.
class _Placed extends StatelessWidget {
  const _Placed({required this.pose, required this.child, this.opacity = 1});

  final Pose pose;
  final double opacity;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
        left: pose.x - stageSize.width / 2,
        right: -pose.x - stageSize.width / 2,
        top: pose.y - stageSize.height / 2,
        bottom: -pose.y - stageSize.height / 2,
        child: Center(
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform(alignment: Alignment.center, transform: pose.matrix, child: child),
          ),
        ),
      );
}

/// 뒤로 두께가 있는 둥근 판 — 같은 모양을 뒤로 조금씩 물려 겹쳐 그린다.
class _SlabPainter extends CustomPainter {
  const _SlabPainter({required this.face, required this.side, required this.radius, required this.depth});

  final Color face, side;
  final double radius, depth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final shape = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final paint = Paint()..color = side;
    for (var z = depth; z > 0; z -= 1.2) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..transform((Matrix4.identity()..translateByDouble(0, 0, z, 1)).storage)
        ..translate(-center.dx, -center.dy)
        ..drawRRect(shape, paint)
        ..restore();
    }
    canvas.drawRRect(shape, Paint()..color = face);
  }

  @override
  bool shouldRepaint(_SlabPainter old) =>
      old.face != face || old.side != side || old.radius != radius || old.depth != depth;
}

/// 폰 한 대. [screen]은 [screenSize] 크기의 화면이다.
class StagePhone extends StatelessWidget {
  const StagePhone({super.key, required this.role, required this.pose, required this.screen, this.opacity = 1, this.dim = 0});

  final PhoneRole role;
  final Pose pose;
  final Widget screen;
  final double opacity;

  /// 화면이 어두워진 정도
  final double dim;

  @override
  Widget build(BuildContext context) => _Placed(
        pose: pose,
        opacity: opacity,
        child: SizedBox.fromSize(
          size: _phoneSize,
          child: CustomPaint(
            painter: _SlabPainter(face: role.color, side: role.side, radius: 25, depth: 13),
            child: Padding(
              padding: const EdgeInsets.all(_bezel),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: GuardianPalette.surface,
                      child: FittedBox(child: SizedBox.fromSize(size: screenSize, child: screen)),
                    ),
                    if (dim > 0) ColoredBox(color: const Color(0xFF1A1C1C).withValues(alpha: dim)),
                    Align(
                      alignment: const Alignment(0, -.965),
                      child: Container(
                        width: 34,
                        height: 7,
                        decoration: BoxDecoration(color: const Color(0xFF1A1C1C), borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// 폰 아래 바닥 그림자
class StageShadow extends StatelessWidget {
  const StageShadow({super.key, required this.pose, this.opacity = 1});

  final Pose pose;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final foot = pose.point(Offset(0, _phoneSize.height / 2));
    final color = const Color(0xFF1A1C1C).withValues(alpha: (AppColors.isDark ? .5 : .2) * opacity.clamp(0.0, 1.0));
    return _Placed(
      pose: Pose(foot.dx + 6, foot.dy - 1),
      child: Container(
        width: 190 * pose.scale,
        height: 26 * pose.scale,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
            transform: const _Squash(26 / 190),
            radius: 3.65,
          ),
        ),
      ),
    );
  }
}

/// 동그란 번짐을 납작하게 누른다.
class _Squash extends GradientTransform {
  const _Squash(this.ratio);

  final double ratio;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.identity()
    ..translateByDouble(bounds.center.dx, bounds.center.dy, 0, 1)
    ..scaleByDouble(1, ratio, 1, 1)
    ..translateByDouble(-bounds.center.dx, -bounds.center.dy, 0, 1);
}

/// 폰 화면에서 앞으로 떠오른 위젯. [p]가 0이면 화면 속 제자리, 1이면 앞에 크게 떠 있다.
class StagePop extends StatelessWidget {
  const StagePop({
    super.key,
    required this.p,
    required this.phone,
    required this.spot,
    required this.child,
    this.to = Offset.zero,
    this.tilt = 0,
    this.flip = 0,
    this.scale = 1,
    this.plate = true,
    this.bump = 0,
  });

  final double p;
  final Pose phone;

  /// 폰 화면 속 원래 자리([screenSize] 좌표)
  final Offset spot;

  /// 떠오른 뒤의 자리
  final Offset to;
  final Widget child;

  /// 떠 있는 동안 좌우로 살짝 도는 각도
  final double tilt;

  /// 위아래로 뒤집히는 각도 — 버튼이 다음 위젯으로 바뀔 때
  final double flip;
  final double scale;

  /// 위젯 뒤에 종이색 판을 깐다. 스스로 바탕이 있는 위젯(푸시 알림)은 false
  final bool plate;

  /// 눌리는 정도
  final double bump;

  @override
  Widget build(BuildContext context) {
    if (p <= 0 || flip.abs() >= math.pi / 2) return const SizedBox.shrink();
    final from = onScreen(phone, spot);
    final small = phone.scale * _screenScale;
    // 곧장 오지 않고 살짝 떠올랐다 온다.
    final lift = math.sin(math.pi * p) * -16;
    return _Placed(
      opacity: (p * 5).clamp(0.0, 1.0),
      pose: Pose(
        mix(from.dx, to.dx, p),
        mix(from.dy, to.dy, p) + lift,
        scale: mix(small, scale, p) * (1 - bump * .05),
        rx: mix(phone.rx, -.05, p) + flip,
        ry: mix(phone.ry, 0, p) + tilt * p,
      ),
      child: plate ? _plate(child) : child,
    );
  }

  static Widget _plate(Widget child) {
    final dark = AppColors.isDark;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A1C1C).withValues(alpha: dark ? .55 : .22),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _SlabPainter(
          face: dark ? const Color(0xFF1E2233) : const Color(0xFFFFFCF2),
          side: dark ? const Color(0xFF39405E) : const Color(0xFFDCD3B4),
          radius: 24,
          depth: 9,
        ),
        child: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    );
  }
}

/// 실제 앱 위젯을 앱에서와 같은 폭([layout])으로 그린 뒤 [width]로 통째로 줄인다 — 줄바꿈과 비율이 앱과 같다.
class AppPiece extends StatelessWidget {
  const AppPiece({super.key, required this.child, this.width = 276, this.layout = 321, this.height});

  final Widget child;
  final double width, layout;

  /// 높이를 정해 줘야 하는 위젯(대상자 카드)의 실제 높이
  final double? height;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: FittedBox(
          fit: BoxFit.fitWidth,
          child: SizedBox(width: layout.w, height: height, child: child),
        ),
      );
}

/// "가족 폰"·"내 폰" 이름표 — 폰 발치에 붙어 다닌다.
class StageTag extends StatelessWidget {
  static const _maxWidth = 148.0;

  const StageTag({super.key, required this.role, required this.pose, required this.text, this.opacity = 1});

  final PhoneRole role;
  final Pose pose;
  final String text;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    final foot = pose.point(Offset(0, _phoneSize.height / 2));
    const style = TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white);
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
    )..layout();
    final width = math.min(_maxWidth, painter.width + 28);
    painter.dispose();
    // 이름이 긴 언어에서도 이름표가 그림 끝에 닿지 않게 한다.
    final half = math.min(stageSize.width / 2 - 62, (stageSize.width - width) / 2 - 8);
    return _Placed(
      opacity: opacity,
      pose: Pose(foot.dx.clamp(-half, half), math.min(foot.dy - 6, stageSize.height / 2 - 24)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: role.color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: role.side.withValues(alpha: .35), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, maxLines: 1, style: style),
        ),
      ),
    );
  }
}

/// 사람이 누르는 손가락. 손끝이 [at](무대 가운데 기준)을 가리킨다.
class StageFinger extends StatelessWidget {
  const StageFinger({super.key, required this.at, required this.show, required this.press, this.ripple = 0});

  final Offset at;

  /// 나타난 정도
  final double show;

  /// 누른 정도
  final double press;

  /// 누른 자리에서 퍼지는 물결(0~1, 0과 1은 보이지 않음)
  final double ripple;

  @override
  Widget build(BuildContext context) {
    if (show <= 0) return const SizedBox.shrink();
    return Positioned.fill(
      child: CustomPaint(
        painter: _FingerPainter(at + stageSize.center(Offset.zero), show.clamp(0.0, 1.0), press, ripple),
      ),
    );
  }
}

class _FingerPainter extends CustomPainter {
  const _FingerPainter(this.at, this.show, this.press, this.ripple);

  final Offset at;
  final double show, press, ripple;

  static RRect _cap(double l, double t, double r, double b) =>
      RRect.fromLTRBR(l, t, r, b, Radius.circular(math.min(r - l, b - t) / 2));

  static final _hand = Path.combine(
    PathOperation.union,
    Path.combine(
      PathOperation.union,
      Path()
        ..addRRect(_cap(-10, 0, 10, 66)) // 검지
        ..addRRect(_cap(7, 34, 25, 70))
        ..addRRect(_cap(22, 38, 40, 72)),
      Path()..addRRect(_cap(37, 44, 53, 76)),
    ),
    Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromLTRBR(-10, 48, 53, 96, const Radius.circular(20))),
      Path()..addPath(Path()..addRRect(_cap(-9, -24, 9, 26)), Offset.zero, matrix4: (Matrix4.identity()
            ..translateByDouble(-14, 66, 0, 1)
            ..rotateZ(-.62))
          .storage),
    ),
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (ripple > 0 && ripple < 1) {
      for (final lag in const [0.0, .22]) {
        final r = ((ripple - lag) / (1 - lag)).clamp(0.0, 1.0);
        if (r <= 0) continue;
        canvas.drawCircle(
          at,
          8 + 34 * r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - r) + .5
            ..color = const Color(0xFFFF9F43).withValues(alpha: .85 * (1 - r)),
        );
      }
    }
    final dark = AppColors.isDark;
    canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: show));
    final away = 1 - press;
    canvas
      ..translate(at.dx + 9 * away + 46 * (1 - show), at.dy + 12 * away + 60 * (1 - show))
      ..rotate(-.34)
      ..scale(1 + .06 * away);
    // 아래로 갈수록 두꺼워 보이게 옆면을 겹쳐 그린다.
    final side = Paint()..color = const Color(0xFFD98F5C);
    for (var i = 5; i > 0; i--) {
      canvas
        ..save()
        ..translate(i * .7, i * .9)
        ..drawPath(_hand, side)
        ..restore();
    }
    canvas.drawPath(
      _hand,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFDDBB), Color(0xFFF6B988)],
        ).createShader(const Rect.fromLTRB(-20, 0, 55, 96)),
    );
    // 손톱과 접힌 손가락 사이
    canvas.drawRRect(_cap(-5.5, 4, 5.5, 17), Paint()..color = const Color(0xFFFFF1E4));
    final fold = Paint()
      ..color = const Color(0xFFDB9A69)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawLine(const Offset(9.5, 50), const Offset(9.5, 68), fold)
      ..drawLine(const Offset(24, 52), const Offset(24, 70), fold)
      ..drawLine(const Offset(38.5, 56), const Offset(38.5, 72), fold)
      // 소매
      ..drawRRect(RRect.fromLTRBR(-13, 90, 57, 122, const Radius.circular(9)),
          Paint()..color = dark ? const Color(0xFFE8A13C) : const Color(0xFFFFB347))
      ..restore();
  }

  @override
  bool shouldRepaint(_FingerPainter old) =>
      old.at != at || old.show != show || old.press != press || old.ripple != ripple;
}

/// 두께 있는 하트 하나 — 안부
class StageHeart extends StatelessWidget {
  const StageHeart({super.key, required this.at, required this.size, this.turn = 0, this.opacity = 1, this.color = red});

  static const red = Color(0xFFF2495C);
  static const grey = Color(0xFF9AA3A8);

  final Offset at;
  final double size, turn, opacity;
  final Color color;

  @override
  Widget build(BuildContext context) => size <= 0 || opacity <= 0
      ? const SizedBox.shrink()
      : _Placed(
          opacity: opacity,
          pose: Pose(at.dx, at.dy, ry: turn, rx: -.08),
          child: CustomPaint(size: Size.square(size), painter: _HeartPainter(color)),
        );
}

class _HeartPainter extends CustomPainter {
  const _HeartPainter(this.color);

  final Color color;

  static final path = Path()
    ..moveTo(0, 9)
    ..relativeCubicTo(-11, -8, -13, -13, -9, -17)
    ..relativeCubicTo(3.5, -3.2, 7.5, -1.3, 9, 2)
    ..relativeCubicTo(1.5, -3.3, 5.5, -5.2, 9, -2)
    ..relativeCubicTo(4, 4, 2, 9, -9, 17)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 22);
    final hsl = HSLColor.fromColor(color);
    final side = Paint()..color = hsl.withLightness(hsl.lightness * .68).toColor();
    for (var z = 5.0; z > 0; z -= .5) {
      canvas
        ..save()
        ..transform((Matrix4.identity()..translateByDouble(0, 0, z * size.width / 22, 1)).storage)
        ..drawPath(path, side)
        ..restore();
    }
    canvas
      ..drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [hsl.withLightness(math.min(1, hsl.lightness * 1.22)).toColor(), color],
          ).createShader(const Rect.fromLTRB(-11, -10, 11, 9)),
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(-5, -5), width: 4.6, height: 2.9),
        Paint()..color = Colors.white.withValues(alpha: .55),
      );
  }

  @override
  bool shouldRepaint(_HeartPainter old) => old.color != color;
}

/// [from]에서 [to]로 둥글게 날아가는 하트와 뒤따르는 작은 하트들. [p] 0~1
class StageFlight extends StatelessWidget {
  const StageFlight({super.key, required this.from, required this.to, required this.p, this.rise = 90, this.color = StageHeart.red, this.size = 40});

  final Offset from, to;
  final double p, rise, size;
  final Color color;

  /// 길 위의 자리
  static Offset along(Offset a, Offset b, double p, double rise) {
    final mid = Offset((a.dx + b.dx) / 2, math.min(a.dy, b.dy) - rise);
    return a * ((1 - p) * (1 - p)) + mid * (2 * p * (1 - p)) + b * (p * p);
  }

  @override
  Widget build(BuildContext context) {
    if (p <= 0 || p >= 1) return const SizedBox.shrink();
    return Positioned.fill(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 4; i >= 0; i--)
            if (p - i * .055 case final q when q > 0)
              StageHeart(
                at: along(from, to, q, rise),
                // 떠오르며 커지고 도착하며 작아진다.
                size: size * (i == 0 ? 1 : .42 - i * .06) * math.min(1, math.min(q * 6, .45 + (1 - q) * 3)),
                turn: i == 0 ? math.sin(q * math.pi * 2) * .7 : 0,
                opacity: i == 0 ? 1 : .55 - i * .1,
                color: color,
              ),
        ],
      ),
    );
  }
}

/// 두 폰을 잇는 길. [p]만큼 그려진다.
class StageLink extends StatelessWidget {
  const StageLink({super.key, required this.from, required this.to, required this.p, this.rise = 90, this.opacity = 1});

  final Offset from, to;
  final double p, rise, opacity;

  @override
  Widget build(BuildContext context) => p <= 0 || opacity <= 0
      ? const SizedBox.shrink()
      : Positioned.fill(child: CustomPaint(painter: _LinkPainter(from, to, p, rise, opacity)));
}

class _LinkPainter extends CustomPainter {
  const _LinkPainter(this.from, this.to, this.p, this.rise, this.opacity);

  final Offset from, to;
  final double p, rise, opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    const n = 26;
    for (var i = 0; i <= n * p; i++) {
      final q = i / n;
      canvas.drawCircle(
        StageFlight.along(from, to, q, rise) + o,
        2.6,
        Paint()
          ..color = Color.lerp(PhoneRole.sender.color, PhoneRole.receiver.color, from.dx < to.dx ? q : 1 - q)!.withValues(alpha: .75 * opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_LinkPainter old) =>
      old.p != p || old.from != from || old.to != to || old.rise != rise || old.opacity != opacity;
}

/// 뒷배경 — 시각([hour], 24를 넘으면 다음 날)에 따라 바뀌는 하늘과 폰이 서 있는 탁자
class StageBackdrop extends StatelessWidget {
  const StageBackdrop({super.key, required this.hour, this.alarm = 0});

  final double hour;

  /// 긴급할 때 붉게 물드는 정도
  final double alarm;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: CustomPaint(painter: _BackdropPainter(hour, alarm, AppColors.isDark)),
      );
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.hour, this.alarm, this.dark);

  final double hour, alarm;
  final bool dark;

  // (시각, 하늘 위, 하늘 아래)
  static const _sky = [
    (0.0, Color(0xFF39437F), Color(0xFF6E70AE)),
    (5.0, Color(0xFF4B5390), Color(0xFF9C8DBD)),
    (7.0, Color(0xFFA9D6F2), Color(0xFFFFE7CF)),
    (15.5, Color(0xFFA8DCF5), Color(0xFFEFF7EE)),
    (18.0, Color(0xFFA9B4E8), Color(0xFFFFD3AE)),
    (20.0, Color(0xFF39437F), Color(0xFF6E70AE)),
    (24.0, Color(0xFF39437F), Color(0xFF6E70AE)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final h = hour % 24;
    var i = 0;
    while (i < _sky.length - 2 && _sky[i + 1].$1 <= h) {
      i++;
    }
    final (a, b) = (_sky[i], _sky[i + 1]);
    final q = (h - a.$1) / (b.$1 - a.$1);
    Color tone(Color c) {
      final lit = dark ? Color.lerp(c, const Color(0xFF0E1020), .62)! : c;
      return Color.lerp(lit, const Color(0xFFE5484D), alarm * .45)!;
    }

    final all = Offset.zero & size;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(all, const Radius.circular(28)))
      ..drawRect(
        all,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tone(Color.lerp(a.$2, b.$2, q)!), tone(Color.lerp(a.$3, b.$3, q)!)],
            stops: const [0, .8],
          ).createShader(all),
      );
    // 해는 6~19시, 달은 19~6시에 왼쪽에서 오른쪽으로 넘어간다.
    void orb(double from, double span, Color color, double r) {
      final p = ((h - from) % 24) / span;
      if (p < 0 || p > 1) return;
      final at = Offset(size.width * (-.05 + 1.1 * p), size.height * (.34 - .27 * math.sin(math.pi * p)));
      canvas
        ..drawCircle(at, r * 1.9, Paint()..color = color.withValues(alpha: .18))
        ..drawCircle(at, r, Paint()..color = color.withValues(alpha: dark ? .8 : 1));
    }

    orb(6, 13, const Color(0xFFFFC94A), 17);
    orb(19, 11, const Color(0xFFFFF3CF), 13);
    // 탁자
    final top = size.height * .8;
    final table = Path()
      ..moveTo(0, top + 14)
      ..quadraticBezierTo(size.width / 2, top - 12, size.width, top + 14)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas
      ..drawPath(
        table,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0xFF3A3450), Color(0xFF25223A)]
                : const [Color(0xFFF8E3BF), Color(0xFFEBCB9B)],
          ).createShader(Rect.fromLTRB(0, top - 12, size.width, size.height)),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.hour != hour || old.alarm != alarm || old.dark != dark;
}

/// 번역문의 방향 — 폰의 좌우 자리는 언어와 상관없이 같고, 위젯 안쪽만 언어를 따른다.
TextDirection get contentDirection => Get.locale?.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;
