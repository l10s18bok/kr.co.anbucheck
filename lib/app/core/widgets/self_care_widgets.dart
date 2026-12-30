import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// "나를 위한 안부" 화면 전용 색.
class SelfCareColors {
  SelfCareColors._();

  static Color get teal => AppColors.isDark ? const Color(0xFF4FD1BE) : const Color(0xFF00685E);
  static Color get orange => AppColors.isDark ? const Color(0xFFFF9D5C) : const Color(0xFFE65100);
  static Color get accent => GuardianPalette.accent;

  /// 얇은 구분선(표의 줄 사이) — 종이 바탕 위의 옅은 선
  static Color get divider => AppColors.isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE7DFC5);
}

/// 등록 단계의 색 — 단계가 올라갈수록 라이트는 진해지고, 다크는 밝아진다(어두운 바탕에서 또렷해지게).
class SelfCareStepTone {
  const SelfCareStepTone(this.color, this.top, this.bottom, this.edge, this.text);

  final Color color;
  final Color top;
  final Color bottom;

  /// 볼록한 버튼의 아래 옆면
  final Color edge;
  final Color text;

  static const _light = [
    SelfCareStepTone(Color(0xFFB4C0F7), Color(0xFFBEC9F8), Color(0xFFA6B1E3), Color(0xFF737B9E), Color(0xFF161F5C)),
    SelfCareStepTone(Color(0xFF5366D3), Color(0xFF6B7BD9), Color(0xFF4C5EC2), Color(0xFF354187), Colors.white),
    SelfCareStepTone(Color(0xFF33439F), Color(0xFF505DAC), Color(0xFF2F3E92), Color(0xFF212B66), Colors.white),
    SelfCareStepTone(Color(0xFF161F5C), Color(0xFF373E73), Color(0xFF141D55), Color(0xFF0E143B), Colors.white),
  ];

  static const _dark = [
    SelfCareStepTone(Color(0xFF3D4CA8), Color(0xFF5160B8), Color(0xFF36449A), Color(0xFF232D69), Colors.white),
    SelfCareStepTone(Color(0xFF5B6DD6), Color(0xFF7080DE), Color(0xFF5263C6), Color(0xFF36438C), Colors.white),
    SelfCareStepTone(Color(0xFF8A99EA), Color(0xFF9CA9EE), Color(0xFF7D8CDC), Color(0xFF535F9E), Color(0xFF10163F)),
    SelfCareStepTone(Color(0xFFBCC7FF), Color(0xFFCBD4FF), Color(0xFFAFBBF5), Color(0xFF7681B4), Color(0xFF10163F)),
  ];

  /// [step] 1~4
  static SelfCareStepTone of(int step) => (AppColors.isDark ? _dark : _light)[(step - 1).clamp(0, 3)];
}

/// 아래에 고정되는 단계 버튼 — 아직 못 누르면 움푹 들어가 있고, 누를 수 있게 되면 볼록 올라오며 화살표가 나온다.
class SelfCareStepButton extends StatefulWidget {
  const SelfCareStepButton({
    super.key,
    required this.label,
    required this.step,
    required this.enabled,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.busy = false,
  });

  final String label;

  /// 색 단계(1~4)
  final int step;
  final bool enabled;
  final VoidCallback onPressed;
  final IconData icon;

  /// 서버 응답을 기다리는 중
  final bool busy;

  @override
  State<SelfCareStepButton> createState() => _SelfCareStepButtonState();
}

class _SelfCareStepButtonState extends State<SelfCareStepButton> with TickerProviderStateMixin {
  /// 0 움푹 ↔ 1 볼록
  late final AnimationController _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
    reverseDuration: const Duration(milliseconds: 200),
    value: widget.enabled ? 1 : 0,
  );
  late final AnimationController _nudge =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2700));
  bool _pressed = false;

  @override
  void didUpdateWidget(SelfCareStepButton old) {
    super.didUpdateWidget(old);
    if (widget.enabled == old.enabled) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _rise.value = widget.enabled ? 1 : 0;
    } else if (widget.enabled) {
      _rise.forward(from: 0).whenComplete(() {
        if (mounted && widget.enabled) _nudge.forward(from: 0);
      });
    } else {
      _nudge.stop();
      _nudge.value = 0;
      _rise.reverse();
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _nudge.dispose();
    super.dispose();
  }

  static const double _lift = 4;
  static const double _edge = 5;

  @override
  Widget build(BuildContext context) {
    final tone = SelfCareStepTone.of(widget.step);
    final dark = AppColors.isDark;
    final offFill = dark ? const Color(0xFF202020) : const Color(0xFFEDE5C8);
    final offText = dark ? const Color(0xFF9A9A9A) : const Color(0xFF6F6A55);
    final tappable = widget.enabled && !widget.busy;
    final radius = BorderRadius.circular(16.r);

    return Semantics(
      container: true,
      button: true,
      enabled: tappable,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: tappable ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: tappable
            ? () {
                HapticFeedback.selectionClick();
                widget.onPressed();
              }
            : null,
        child: AnimatedBuilder(
          animation: Listenable.merge([_rise, _nudge]),
          builder: (context, _) {
            final t = _rise.value;
            final fill = Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0));
            // 올라올 때 목표보다 조금 더 튀었다가 제자리로 내려온다.
            final overshoot = _rise.status == AnimationStatus.forward ? math.sin(t * math.pi) * 5 : 0.0;
            final up = _pressed ? -1.0 : (_lift * fill + overshoot);
            final edge = _pressed ? 0.0 : _edge * fill;
            final arrow = ((t - 0.7) / 0.3).clamp(0.0, 1.0);
            final nudge = math.sin(_nudge.value * 3 * 2 * math.pi).abs() * 5 * (_nudge.isAnimating ? 1 : 0);
            return Padding(
              padding: const EdgeInsets.only(top: 10, bottom: _edge + 3),
              child: Transform.translate(
                offset: Offset(0, -up),
                child: CustomPaint(
                  painter: _StepButtonPainter(
                    tone: tone,
                    offFill: offFill,
                    raised: fill,
                    edge: edge,
                    radius: 16.r,
                    dark: dark,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: 60.h, minWidth: double.infinity),
                    child: ClipRRect(
                      borderRadius: radius,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                widget.label,
                                textAlign: TextAlign.center,
                                style: AppTextTheme.labelLarge(
                                  color: Color.lerp(offText, tone.text, fill),
                                  fw: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (widget.busy)
                              Padding(
                                padding: EdgeInsets.only(left: 10.w),
                                child: SizedBox.square(
                                  dimension: 18.w,
                                  child: CircularProgressIndicator(strokeWidth: 2.4, color: tone.text),
                                ),
                              )
                            else
                              // 높이도 정해 둔다 — OverflowBox는 주어진 높이를 다 차지하려 해 버튼이 끝없이 커진다.
                              SizedBox(
                                width: 26.w * arrow,
                                height: 20.w,
                                child: Opacity(
                                  opacity: arrow,
                                  child: Transform.translate(
                                    offset: Offset(nudge * (Directionality.of(context) == TextDirection.rtl ? -1 : 1), 0),
                                    child: OverflowBox(
                                      maxWidth: 26.w,
                                      child: Icon(widget.icon, size: 20.w, color: tone.text),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StepButtonPainter extends CustomPainter {
  _StepButtonPainter({
    required this.tone,
    required this.offFill,
    required this.raised,
    required this.edge,
    required this.radius,
    required this.dark,
  });

  final SelfCareStepTone tone;
  final Color offFill;

  /// 0 움푹 ~ 1 볼록
  final double raised;
  final double edge;
  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (raised > 0) {
      canvas.drawRRect(
        rrect.shift(Offset(0, edge + 5)),
        Paint()
          ..color = const Color(0xFF4355B9).withValues(alpha: 0.34 * raised)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(rrect.shift(Offset(0, edge)), Paint()..color = tone.edge.withValues(alpha: raised));
    }

    canvas.drawRRect(rrect, Paint()..color = offFill);

    // 움푹한 안쪽 그림자 — 위쪽 안은 어둡고 아래쪽 안은 밝다.
    if (raised < 1) {
      canvas.save();
      canvas.clipRRect(rrect);
      final outside = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(40))
        ..addRRect(rrect);
      canvas.drawPath(
        outside.shift(const Offset(0, 4)),
        Paint()
          ..color = (dark ? Colors.black : const Color(0xFF8A7D4D)).withValues(alpha: (dark ? 0.75 : 0.5) * (1 - raised))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawPath(
        outside.shift(const Offset(0, -2)),
        Paint()
          ..color = Colors.white.withValues(alpha: (dark ? 0.06 : 0.8) * (1 - raised))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
      );
      canvas.restore();
    }

    if (raised > 0) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              tone.top.withValues(alpha: raised),
              tone.color.withValues(alpha: raised),
              tone.bottom.withValues(alpha: raised),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
      // 윗면 가장자리의 옅은 빛
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRRect(
        rrect.inflate(0.5).shift(const Offset(0, 1)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.center,
            colors: [Colors.white.withValues(alpha: 0.45 * raised), Colors.white.withValues(alpha: 0)],
          ).createShader(rect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StepButtonPainter old) =>
      old.raised != raised || old.edge != edge || old.tone != tone || old.offFill != offFill || old.dark != dark;
}

/// 4칸 진행 막대 — 지나온 칸마다 그 단계의 색으로 칠한다.
class SelfCareProgress extends StatelessWidget {
  const SelfCareProgress({super.key, required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final off = AppColors.isDark ? const Color(0xFF333333) : const Color(0xFFDDD6BD);
    return Semantics(
      label: '$step / 4',
      child: Row(
        children: [
          for (var i = 1; i <= 4; i++) ...[
            if (i > 1) SizedBox(width: 6.w),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 8,
                decoration: BoxDecoration(
                  color: i <= step ? SelfCareStepTone.of(i).color : off,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 본문만 스크롤하고 버튼은 아래에 고정하는 틀. 내용이 넘치면 스크롤 막대를 늘 보여 준다.
class SelfCareScaffold extends StatefulWidget {
  const SelfCareScaffold({
    super.key,
    required this.title,
    required this.children,
    required this.footer,
    this.onBack,
    this.onLeave,
    this.progress,
    this.requireScrollToEnd,
    this.overlay,
  }) : child = null;

  /// 내리지 않는 화면 — [child]가 남은 높이를 모두 쓴다(움직이는 소개).
  const SelfCareScaffold.fixed({
    super.key,
    required this.title,
    required Widget this.child,
    required this.footer,
    this.onBack,
    this.onLeave,
  })  : children = const [],
        progress = null,
        requireScrollToEnd = null,
        overlay = null;

  final String title;
  final Widget? child;

  /// null이면 뒤로 가기 화살표를 그리지 않는다(완료 화면)
  final VoidCallback? onBack;

  /// 제목 줄 오른쪽 끝의 X — 어느 단계에서든 화면을 한 번에 닫는다. null이면 그리지 않는다.
  final VoidCallback? onLeave;

  /// 진행 막대(1~4). null이면 그리지 않는다.
  final int? progress;
  final List<Widget> children;
  final Widget footer;

  /// 끝까지 내려 봤을 때(또는 처음부터 다 보일 때) 한 번 불린다. 주면 "아래로 내려 주세요"를 함께 보여 준다.
  final VoidCallback? requireScrollToEnd;

  /// 화면 전체 위에 덧그릴 것(완료 화면의 폭죽)
  final Widget? overlay;

  @override
  State<SelfCareScaffold> createState() => _SelfCareScaffoldState();
}

class _SelfCareScaffoldState extends State<SelfCareScaffold> {
  final _scroll = ScrollController();
  bool _moreBelow = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _check() {
    if (!mounted || !_scroll.hasClients || widget.requireScrollToEnd == null) return;
    final p = _scroll.position;
    if (!p.hasContentDimensions) return;
    final atEnd = p.pixels >= p.maxScrollExtent - 6;
    if (atEnd) widget.requireScrollToEnd!();
    if (_moreBelow == atEnd) setState(() => _moreBelow = !atEnd);
  }

  @override
  Widget build(BuildContext context) {
    final bg = GuardianPalette.surface;
    final page = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          leading: widget.onBack == null
              ? null
              : IconButton(
                  icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.onSurface, size: 20.w),
                  onPressed: widget.onBack,
                ),
          // 이름이 긴 언어에서 잘리지 않게 자리에 맞춰 줄인다
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(widget.title, style: AppTextTheme.headlineSmall()),
          ),
          // 하나만 둔다 — 둘 이상이면 아이폰에서 제목이 가운데가 아니라 왼쪽에 붙는다.
          actions: [
            if (widget.onLeave != null)
              Padding(
                padding: EdgeInsets.only(right: 4.w),
                child: IconButton(
                  icon: Icon(Icons.close_rounded, color: AppColors.onSurface, size: 24.w),
                  onPressed: widget.onLeave,
                ),
              ),
          ],
        ),
        // 오른쪽은 풀어 둔다 — iPhone Duo는 오른쪽 시스템 영역(시간·Wi‑Fi)이 넓어 본문이 좁게 꺾인다.
        // 대시보드·연결·알림과 같은 규칙. 제목 줄의 X는 AppBar가 알아서 안쪽에 둔다.
        body: SafeArea(
          top: false,
          right: false,
          child: Column(
            children: [
              Expanded(
                child: widget.child != null
                    ? Padding(
                        padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
                        child: widget.child,
                      )
                    : Stack(
                  children: [
                    // 글자 크기·접기 등으로 높이가 바뀌면 "다 보이는지"를 다시 판단한다.
                    NotificationListener<ScrollMetricsNotification>(
                      onNotification: (_) {
                        WidgetsBinding.instance.addPostFrameCallback((_) => _check());
                        return false;
                      },
                      child: RawScrollbar(
                        controller: _scroll,
                        thumbVisibility: true,
                        thickness: 5,
                        radius: const Radius.circular(3),
                        thumbColor: GuardianPalette.accent.withValues(alpha: 0.75),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.horizontalMargin,
                            AppSpacing.vxs,
                            AppSpacing.horizontalMargin,
                            AppSpacing.vlg,
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.progress != null) ...[
                                  SelfCareProgress(step: widget.progress!),
                                  SizedBox(height: 18.h),
                                ],
                                ...widget.children,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.requireScrollToEnd != null)
                      Positioned(
                        left: 0,
                        right: 12,
                        bottom: 0,
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _moreBelow ? 1 : 0,
                            duration: const Duration(milliseconds: 250),
                            child: Container(
                              height: 74.h,
                              alignment: Alignment.bottomCenter,
                              padding: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [bg.withValues(alpha: 0), bg],
                                  stops: const [0, 0.7],
                                ),
                              ),
                              child: Text(
                                '${'self_care_scroll_down'.tr} ↓',
                                style: AppTextTheme.labelMedium(
                                  color: GuardianPalette.accent,
                                  fw: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(AppSpacing.horizontalMargin, 0, AppSpacing.horizontalMargin, 8.h),
                child: widget.footer,
              ),
            ],
          ),
        ),
      ),
    );
    if (widget.overlay == null) return page;
    return Stack(children: [page, Positioned.fill(child: IgnorePointer(child: widget.overlay!))]);
  }
}

/// 화면 위쪽의 큰 글
class SelfCareHeadline extends StatelessWidget {
  const SelfCareHeadline(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: AppTextTheme.headlineMedium(fw: FontWeight.w800).copyWith(fontSize: 21.sp, height: 1.34),
      );
}

/// 채움 없는 테두리 상자(종이 디자인)
class SelfCareBox extends StatelessWidget {
  const SelfCareBox({super.key, required this.child, this.line, this.padding});

  final Widget child;

  /// 테두리 색 — 상자의 뜻을 말한다(남색 안내 · 청록 확인 · 주황 주의). 없으면 중립.
  final Color? line;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding ?? EdgeInsets.all(14.w),
        decoration: PaperStyle.box(line: line, width: line == null ? PaperStyle.line : 1, radius: 14.r),
        child: child,
      );
}

/// 작은 설명 글
class SelfCareNote extends StatelessWidget {
  const SelfCareNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextTheme.bodySmall().copyWith(fontSize: 13.sp, height: 1.45));
}

/// 입력칸 이름 + 입력칸
class SelfCareField extends StatelessWidget {
  const SelfCareField({
    super.key,
    this.label,
    required this.controller,
    this.hint,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.enabled = true,
    this.onChanged,
    this.focusNode,
    this.textInputAction,
    this.autofillHints = const [],
    this.semanticLabel,
  });

  final String? label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide(color: color, width: width),
        );
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      maxLines: maxLines,
      minLines: maxLines > 1 ? 4 : 1,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autocorrect: keyboardType != TextInputType.emailAddress,
      enableSuggestions: keyboardType != TextInputType.emailAddress,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      scrollPadding: EdgeInsets.only(bottom: 120.h),
      style: AppTextTheme.bodyLarge(),
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: maxLines,
        hintStyle: AppTextTheme.bodyLarge(color: AppColors.textTertiary),
        filled: true,
        fillColor: Colors.transparent,
        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
        border: border(PaperStyle.neutralLine, 1),
        enabledBorder: border(PaperStyle.neutralLine, 1),
        disabledBorder: border(PaperStyle.neutralLine, PaperStyle.line),
        focusedBorder: border(GuardianPalette.accent, 2),
      ),
    );
    if (label == null) return Semantics(label: semanticLabel, child: field);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label!, style: AppTextTheme.labelMedium(color: AppColors.onSurface, fw: FontWeight.w700)),
        SizedBox(height: 6.h),
        field,
      ],
    );
  }
}

/// 테두리만 있는 작은 버튼
class SelfCareOutlineButton extends StatelessWidget {
  const SelfCareOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.line,
    this.selected = false,
    this.height,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? line;
  final bool selected;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final color = line ?? GuardianPalette.accent;
    final enabled = onPressed != null;
    final fg = !enabled
        ? AppColors.textTertiary
        : selected
            ? (AppColors.isDark ? const Color(0xFF10163F) : Colors.white)
            : AppColors.onSurface;
    return Semantics(
      container: true,
      selected: selected,
      child: Material(
        color: selected ? color : Colors.transparent,
        shape: PaperStyle.buttonShape(
          enabled ? color : AppColors.outlineVariant,
          width: 1.2,
          radius: 14.r,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: height ?? 48.h),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: AppTextTheme.labelMedium(color: fg, fw: FontWeight.w700),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 체크 상자 + 글(동의·위치 포함·받을 사람 고르기)
class SelfCareCheckRow extends StatelessWidget {
  const SelfCareCheckRow({
    super.key,
    required this.checked,
    required this.onTap,
    required this.child,
    this.boxed = true,
  });

  final bool checked;
  final VoidCallback? onTap;
  final Widget child;

  /// 테두리 상자로 감쌀지
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return Semantics(
      checked: checked,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14.r),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: BoxConstraints(minHeight: 48.h),
          padding: boxed ? EdgeInsets.symmetric(horizontal: 12.w, vertical: 11.h) : EdgeInsets.symmetric(vertical: 6.h),
          decoration: boxed
              ? PaperStyle.box(line: checked ? accent : PaperStyle.neutralLine, width: 1, radius: 14.r)
              : null,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 24.w,
                height: 24.w,
                decoration: BoxDecoration(
                  color: checked ? accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(7.r),
                  border: Border.all(color: checked ? accent : AppColors.textTertiary, width: 1.6),
                ),
                child: checked
                    ? Icon(Icons.check_rounded,
                        size: 17.w, color: AppColors.isDark ? const Color(0xFF10163F) : Colors.white)
                    : null,
              ),
              SizedBox(width: 10.w),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// 표의 한 줄 — 왼쪽 이름(+작은 글), 오른쪽 값이나 동작
class SelfCareRow extends StatelessWidget {
  const SelfCareRow({
    super.key,
    required this.label,
    this.sub,
    this.warning,
    this.trailing,
    this.onTap,
    this.last = false,
    this.chevron = false,
    this.shortValue = false,
  });

  final String label;
  final String? sub;

  /// 이름 아래의 주황 기록("전달되지 않음 · …")
  final String? warning;
  final String? trailing;
  final VoidCallback? onTap;
  final bool last;
  final bool chevron;

  /// 값이 짧고 이름이 긴 줄 — 이름에 자리를 먼저 준다
  final bool shortValue;

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    final left = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextTheme.bodyMedium(color: AppColors.textPrimary)),
        if (sub != null) Text(sub!, style: AppTextTheme.bodySmall().copyWith(fontSize: 13.sp, height: 1.4)),
        if (warning != null)
          Text(
            warning!,
            style: AppTextTheme.bodySmall(color: SelfCareColors.orange, fw: FontWeight.w700)
                .copyWith(fontSize: 13.sp, height: 1.4),
          ),
      ],
    );
    final right = trailing == null
        ? null
        : Text(
            // 이메일이 길면 글자 중간이 아니라 @ 뒤에서 줄이 바뀌게 한다(폭 0 공백).
            trailing!.replaceAll('@', '@\u200B'),
            semanticsLabel: trailing,
            textAlign: TextAlign.end,
            style: AppTextTheme.bodyMedium(color: accent, fw: FontWeight.w700),
          );
    // 왼쪽이 이름뿐이면 값(이메일 등)에 자리를 먼저 주고, 왼쪽에 내용이 있으면 왼쪽에 자리를 준다.
    final wideValue = right != null && sub == null && warning == null && !shortValue;
    final content = Container(
      constraints: BoxConstraints(minHeight: 48.h),
      padding: EdgeInsets.symmetric(vertical: 10.h),
      decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: SelfCareColors.divider))),
      child: LayoutBuilder(
        builder: (context, box) {
          Widget cap(Widget child) =>
              ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * 0.38), child: child);
          return Row(
            children: [
              if (wideValue) cap(left) else Expanded(child: left),
              if (right != null) ...[
                SizedBox(width: 10.w),
                if (wideValue) Expanded(child: right) else cap(right),
              ],
              if (chevron) Icon(Icons.chevron_right_rounded, color: accent, size: 20.w),
            ],
          );
        },
      ),
    );
    return onTap == null ? content : InkWell(onTap: onTap, child: content);
  }
}
