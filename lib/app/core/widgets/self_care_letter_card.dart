import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';

/// 홈의 "나를 위한 안부" 상자 — 우표가 붙은 편지봉투(나에게 보내는 편지, 2026-12-16 사용자 요청).
///
/// 덮개가 접힌 살구색 봉투를 바탕에 그리고, 그 위에 이름·한 줄 설명과 하트 우표, 소인, [시작하기]를 올린다.
/// 아랍어는 우표가 왼쪽 위로 간다.
class SelfCareLetterCard extends StatelessWidget {
  const SelfCareLetterCard({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final padding = 18.w;
    final buttonHeight = 48.h;
    final dark = AppColors.isDark;
    return _EnvelopeBackground(
      below: padding + buttonHeight,
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: 72.h),
                  child: Padding(
                    // 우표와 소인이 놓이는 자리를 비운다
                    padding: EdgeInsetsDirectional.only(end: 84.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('self_care_title'.tr, style: AppTextTheme.bodyLarge(fw: FontWeight.w700)),
                        SizedBox(height: 4.h),
                        Text(
                          'self_care_home_desc'.tr,
                          // 살구색 종이 위라 회색 대신 짙은 갈색
                          style: AppTextTheme.bodySmall(
                            color: dark ? const Color(0xFFD9CDBA) : const Color(0xFF6A5333),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(height: 14.h),
                // 글자 폭만큼만 — 봉투를 가리지 않게 가운데에 작게 둔다
                Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: 116.w),
                    child: IntrinsicWidth(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF2E271E) : const Color(0xFFFFFAEE),
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        child: SelfCareOutlineButton(
                          label: 'common_start'.tr,
                          line: SelfCareColors.teal,
                          height: buttonHeight,
                          onPressed: onStart,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            PositionedDirectional(top: -2.h, end: -2.w, child: const ExcludeSemantics(child: _StampWithPostmark())),
          ],
        ),
      ),
    );
  }
}

/// 설정의 항공 엽서 버튼 — 이름과 상태 사이 바탕에 작은 우표. 전체를 누르면 들어간다.
///
/// 홈의 [SelfCareLetterCard]는 대상자를 한 명이라도 등록하면 사라지므로, 그 뒤로는 이것이 주 입구다.
class SelfCareLetterRow extends StatelessWidget {
  const SelfCareLetterRow({super.key, required this.status, required this.onTap});

  /// 시작하기 · 사용 중 · 잠시 멈춤 · 멈춤
  final String status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final ink = dark ? const Color(0xFFD9CDBA) : const Color(0xFF6A5333);
    final stripe = 3.w;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: _PostcardPainter(stripe: stripe, radius: 10.r, dark: dark),
          child: Stack(
            children: [
              // 우표는 바탕 그림 — 글자 자리를 차지하지 않는다. 이름이 긴 언어에서는 글자가 위로 지나가므로 연하게 둔다.
              PositionedDirectional(
                top: 0,
                bottom: 0,
                start: 167.w,
                child: const ExcludeSemantics(
                  child: Center(child: Opacity(opacity: 0.75, child: _StampWithPostmark(scale: 0.58))),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: stripe + 13.w, vertical: stripe + 6.h),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: 46.h),
                  child: Row(
                    children: [
                      const Expanded(child: _LetterRowTitle()),
                      SizedBox(width: 8.w),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: 130.w),
                        child: Text(
                          status,
                          textAlign: TextAlign.end,
                          style: AppTextTheme.bodyMedium(color: ink, fw: FontWeight.w600),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 22.w, color: AppColors.onSurface),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 엽서 버튼의 이름 — 우표 앞에서 끝나면 본문 크기(16), 우표에 닿을 만큼 길면 14로 줄이고 우표 위로 지나가게 둔다
/// (2026-12-19 사용자 결정). 상태 글자에 막혀 두 줄이 될 때 한 낱말만 떨어지지 않게 번역 값에 \u00a0를 넣어 둔 언어가 있다.
class _LetterRowTitle extends StatelessWidget {
  const _LetterRowTitle();

  @override
  Widget build(BuildContext context) {
    final text = 'self_care_title'.tr;
    final style = AppTextTheme.bodyLarge(fw: FontWeight.w700);
    final painter = TextPainter(
      text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final reachesStamp = painter.width > 160.w; // 버튼 안쪽 여백부터 우표 그림까지
    painter.dispose();
    return Text(text, style: reachesStamp ? style.copyWith(fontSize: 14.sp, height: 1.35) : style);
  }
}

/// 항공 엽서 — 봉투와 같은 살구색 종이에 청록·빨강 사선 줄무늬 테두리
class _PostcardPainter extends CustomPainter {
  const _PostcardPainter({required this.stripe, required this.radius, required this.dark});

  final double stripe;
  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final gap = dark ? const Color(0xFFCFC4B0) : const Color(0xFFFFFEF8);
    final teal = dark ? const Color(0xFF2E8678) : const Color(0xFF1F8A7E);
    final red = dark ? const Color(0xFFB0594B) : const Color(0xFFE0705F);
    canvas.drawRRect(
      outer.shift(const Offset(0, 3)),
      Paint()
        ..color = (dark ? Colors.black : const Color(0xFF5A3A12)).withValues(alpha: dark ? 0.45 : 0.20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRRect(outer, Paint()..color = gap);
    final band = stripe * 1.8;
    final slant = size.height;
    var i = 0;
    for (var x = -slant; x < size.width; x += band * 1.7, i++) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + slant, 0)
          ..lineTo(x + slant + band, 0)
          ..lineTo(x + band, size.height)
          ..close(),
        Paint()..color = i.isEven ? teal : red,
      );
    }
    final inner = (Offset.zero & size).deflate(stripe);
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, Radius.circular(math.max(2, radius - stripe))),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF4E4232), Color(0xFF43382B)]
              : const [Color(0xFFFBE5C3), Color(0xFFF6DAB0)],
        ).createShader(inner),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PostcardPainter old) => old.dark != dark || old.stripe != stripe || old.radius != radius;
}

/// 봉투 그림을 바탕에 깐다. 덮개 끝은 [시작하기] 버튼 바로 위에서 멈춘다([below] = 버튼과 아래 여백의 높이).
class _EnvelopeBackground extends StatelessWidget {
  const _EnvelopeBackground({required this.below, required this.child});

  final double below;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => CustomPaint(
                painter: _EnvelopePainter(
                  flapTip: box.maxHeight - below - 4.h,
                  radius: 8.r,
                  dark: AppColors.isDark,
                ),
              ),
            ),
          ),
          child,
        ],
      );
}

/// 하트 우표와 그 위에 걸친 소인
class _StampWithPostmark extends StatelessWidget {
  const _StampWithPostmark({this.scale = 1});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final width = 54.w * scale;
    final height = 66.w * scale;
    return SizedBox(
      width: width + 22.w * scale,
      height: height + 6.w * scale,
      child: Stack(
        children: [
          PositionedDirectional(
            top: 0,
            end: 0,
            child: Transform.rotate(
              angle: rtl ? -0.05 : 0.05,
              child: CustomPaint(
                painter: _StampPainter(dark: dark),
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Padding(
                    padding: EdgeInsets.all(6.w * scale),
                    child: ClipRRect(borderRadius: BorderRadius.circular(1.5.r), child: const _AppIconPicture()),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: CustomPaint(painter: _PostmarkPainter(dark: dark, rtl: rtl))),
        ],
      ),
    );
  }
}

/// 우표 그림 — 앱 아이콘의 하트를 같은 분홍 바탕 위에 얹고 아래에 이름을 적는다.
///
/// 이름은 모든 언어에서 "Anbu"다(그림의 일부, 2026-12-16 사용자 결정).
class _AppIconPicture extends StatelessWidget {
  const _AppIconPicture();

  // 512px 아이콘 안에서 하트의 폭과 가운데
  static const _heartWidth = 270.0;
  static const _heartCenter = Offset(257, 241);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final k = box.maxWidth * 0.60 / _heartWidth;
          final center = Offset(box.maxWidth / 2, box.maxHeight * 0.40);
          return Stack(
            children: [
              // 아이콘 바탕과 같은 분홍 — 하트 둘레는 거의 희고 가장자리로 갈수록 짙다
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -0.2),
                      radius: 0.95,
                      colors: [Color(0xFFFFF4F7), Color(0xFFFFE6EE), Color(0xFFFBC4D9)],
                      stops: [0, 0.45, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: center.dx - _heartCenter.dx * k,
                top: center.dy - _heartCenter.dy * k,
                width: 512 * k,
                height: 512 * k,
                // 하트 바깥(아이콘의 둥근 네모)은 바탕에 스며들게 지운다
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const RadialGradient(
                    center: Alignment(257 / 256 - 1, 241 / 256 - 1),
                    radius: 185 / 512,
                    colors: [Colors.black, Colors.black, Colors.transparent],
                    stops: [0, 0.80, 1],
                  ).createShader(rect),
                  child: Image.asset('assets/icon/app_icon_512.png', filterQuality: FilterQuality.medium),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: box.maxWidth * 0.05,
                child: Text(
                  'Anbu',
                  textAlign: TextAlign.center,
                  textScaler: TextScaler.noScaling, // 그림의 일부 — 우표 밖으로 넘치지 않게
                  style: TextStyle(
                    fontSize: box.maxWidth * 0.24,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFFD81F4A),
                  ),
                ),
              ),
            ],
          );
        },
      );
}

/// 편지봉투 뒷면 — 살구색 종이에 V자로 접힌 덮개와 옆 이음선(2026-12-16 사용자가 준 봉투 사진 모양)
class _EnvelopePainter extends CustomPainter {
  const _EnvelopePainter({required this.flapTip, required this.radius, required this.dark});

  /// 덮개 끝이 닿는 높이
  final double flapTip;
  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    final body = dark ? const Color(0xFF43382B) : const Color(0xFFF8DFB8);
    final bodyLow = dark ? const Color(0xFF3B3126) : const Color(0xFFF4D6AA);
    final flap = dark ? const Color(0xFF4E4232) : const Color(0xFFFBE5C3);
    final shade = dark ? Colors.black : const Color(0xFF8A5A22);

    // 그림자 — 넓고 옅은 것으로 떠 있는 느낌을, 좁고 진한 것으로 바닥에 닿은 가장자리를 만든다
    void shadow(double dy, double blur, double alpha) => canvas.drawRRect(
          outer.shift(Offset(0, dy)),
          Paint()
            ..color = (dark ? Colors.black : const Color(0xFF5A3A12)).withValues(alpha: alpha)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
        );
    shadow(8, 9, dark ? 0.55 : 0.30);
    shadow(2, 2, dark ? 0.40 : 0.22);
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [body, bodyLow],
        ).createShader(Offset.zero & size),
    );

    // 아래 모서리에서 덮개 밑으로 들어가는 옆 이음선
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = shade.withValues(alpha: dark ? 0.35 : 0.16);
    final tip = Offset(w * 0.5, flapTip);
    canvas.drawLine(Offset(w * 0.02, h), Offset(w * 0.36, flapTip * 0.74), seam);
    canvas.drawLine(Offset(w * 0.98, h), Offset(w * 0.64, flapTip * 0.74), seam);

    // 덮개 — 위 두 모서리에서 내려와 끝이 둥글다
    final round = w * 0.045;
    final left = (tip - Offset.zero) / (tip - Offset.zero).distance;
    final right = (tip - Offset(w, 0)) / (tip - Offset(w, 0)).distance;
    final p1 = tip - left * round;
    final p2 = tip - right * round;
    final path = Path()
      ..moveTo(0, -2)
      ..lineTo(0, 0)
      ..lineTo(p1.dx, p1.dy)
      ..quadraticBezierTo(tip.dx, tip.dy, p2.dx, p2.dy)
      ..lineTo(w, 0)
      ..lineTo(w, -2)
      ..close();
    canvas.drawPath(
      path.shift(const Offset(0, 2)),
      Paint()
        ..color = shade.withValues(alpha: dark ? 0.5 : 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
    canvas.drawPath(path, Paint()..color = flap);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EnvelopePainter old) =>
      old.dark != dark || old.flapTip != flapTip || old.radius != radius;
}

/// 우표 종이 — 네 변에 톱니 구멍
class _StampPainter extends CustomPainter {
  const _StampPainter({required this.dark});

  final bool dark;

  // ⚠️ 구멍 뚫린 모양을 Path.combine으로 만들어 그리지 말 것 — 구멍 30여 개를 뺀 경로는 안드로이드(Skia)
  // 저사양 GPU에서 한 장 그리는 데 수 초가 걸려 화면 전환이 몇 분씩 멈췄다(2026-12-18 갤럭시 A32 실측,
  // 그림자를 빼도 같았다). 종이를 칠한 뒤 구멍 자리만 지우개(BlendMode.clear)로 지운다.
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gap = size.width / 8;
    final r = gap * 0.30;
    canvas.drawShadow(Path()..addRect(rect.deflate(r)), Colors.black.withValues(alpha: 0.6), 1.5, false);
    canvas.saveLayer(rect.inflate(r), Paint());
    canvas.drawRect(rect, Paint()..color = dark ? const Color(0xFFD9D3C2) : const Color(0xFFFFF6E0));
    final clear = Paint()..blendMode = BlendMode.clear;
    void row(double length, Offset Function(double t) at) {
      final count = (length / gap).round();
      for (var i = 0; i <= count; i++) {
        canvas.drawCircle(at(length * i / count), r, clear);
      }
    }

    row(size.width, (t) => Offset(t, 0));
    row(size.width, (t) => Offset(t, size.height));
    row(size.height, (t) => Offset(0, t));
    row(size.height, (t) => Offset(size.width, t));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.dark != dark;
}

/// 소인 — 우표 모서리에 걸친 겹원과 물결 줄(연한 붉은 잉크)
class _PostmarkPainter extends CustomPainter {
  const _PostmarkPainter({required this.dark, required this.rtl});

  final bool dark;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.016
      ..strokeCap = StrokeCap.round
      ..color = (dark ? const Color(0xFFFF8A80) : const Color(0xFFD64545)).withValues(alpha: 0.36);
    final r = size.width * 0.22;
    final c = Offset(r + 1, size.height - r - 1);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(-0.22);
    canvas.drawCircle(Offset.zero, r, ink);
    canvas.drawCircle(Offset.zero, r * 0.68, ink);
    canvas.drawLine(Offset(-r * 0.4, 0), Offset(r * 0.4, 0), ink);
    for (var i = 0; i < 4; i++) {
      final y = r * (-0.6 + 0.4 * i);
      final start = math.sqrt(r * r - y * y) + r * 0.12;
      final wave = Path()..moveTo(start, y);
      final step = r * 0.42;
      for (var k = 0; k < 4; k++) {
        wave.relativeQuadraticBezierTo(step / 2, (k.isEven ? -1 : 1) * r * 0.22, step, 0);
      }
      canvas.drawPath(wave, ink);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PostmarkPainter old) => old.dark != dark || old.rtl != rtl;
}
