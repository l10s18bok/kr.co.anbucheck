import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// 안부 홈 새 디자인(샘플, 2026-12-12) — "오늘의 궤도".
///
/// · [DayOrbitCard]: 안부 예약 시각(오늘 보고했으면 보고된 시각)을 가리키는 시계 — 시침·분침 + 시침 자리의 상태 표식.
///   궤도 아래에 시각 변경 알약 버튼을 붙인다(항상 활성).
/// · [PulseActionButton]: 안전 보고 — 채움 없이 청록 그라데이션 테두리.
/// · [SosActionButton]: 긴급 요청 — 채움 없이 진홍 그라데이션 테두리.
/// 버튼은 채움색 없이 **테두리에만 버튼 색**을 쓴다(2026-12-12 사용자 요청) — 테두리는 버튼 전용 표식.
abstract class _OrbitColors {
  static bool get dark => AppColors.isDark;

  static Color get teal => dark ? const Color(0xFF5ED6C4) : const Color(0xFF00796B);
  static Color get tealDeep => dark ? const Color(0xFF2BA897) : const Color(0xFF00564D);
  static Color get amber => dark ? const Color(0xFFFFB74D) : const Color(0xFFE65100);
  static Color get slate => dark ? const Color(0xFF9FB8B4) : const Color(0xFF4F6B67);

  /// 검정 계통 — 순수 검정(#000000)은 쓰지 않는다(디자인 시스템)
  static const Color ink = Color(0xFF1A1C1C);

  static Color get track => dark ? Colors.white.withValues(alpha: 0.07) : const Color(0xFF00796B).withValues(alpha: 0.09);
  static Color get tick => dark ? Colors.white.withValues(alpha: 0.22) : const Color(0xFF00564D).withValues(alpha: 0.25);
}

// ── 오늘의 궤도 카드 ───────────────────────────────────────────────────────

class DayOrbitCard extends StatefulWidget {
  const DayOrbitCard({
    super.key,
    required this.state,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    required this.heartbeatTime,
    required this.onScheduleTap,
  });

  /// 'reported' | 'pending' | 'waiting'
  final String state;
  final String title;
  final String body;
  /// 시계 바늘이 가리킬 시각 — 보고 전은 예약 시각, 보고 후는 보고된 시각
  final int hour;
  final int minute;
  /// 시각 변경 버튼에 쓰는 예약 시각 문구(보고 여부와 무관)
  final String heartbeatTime;
  final VoidCallback onScheduleTap;

  @override
  State<DayOrbitCard> createState() => _DayOrbitCardState();
}

class _DayOrbitCardState extends State<DayOrbitCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // 이 화면의 유일한 애니메이션(2026-12-12 사용자 요청) — 화면에 들어올 때마다 바늘이 12시에서
  // 표시 시각까지 돈다. 표시 시각이 바뀌면(시각 변경·보고 완료) 이전 시각에서 새 시각까지 시계 방향으로 돈다.
  // "들어올 때": 새로 열릴 때 + 위에 덮인 화면에서 돌아올 때 + 앱이 다시 앞으로 올 때.
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  // 바늘 위치(바퀴 단위, 0 = 12시). 시계 방향으로만 돌도록 끝값이 시작값보다 크다.
  double _hourFrom = 0, _hourTo = 0, _minFrom = 0, _minTo = 0;
  bool _wasCurrent = true;

  static double _hourTurn(int h, int m) => ((h % 12) + m / 60) / 12;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _replay();
  }

  /// 12시에서 표시 시각까지 다시 돈다(분침은 한 바퀴 돌고 멈춘다).
  void _replay() {
    _hourFrom = 0;
    _minFrom = 0;
    _hourTo = _hourTurn(widget.hour, widget.minute);
    _minTo = widget.minute / 60 + 1;
    _intro.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 위에 덮였던 화면이 닫혀 이 화면이 다시 맨 위가 되면 다시 돈다.
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current && !_wasCurrent) setState(_replay);
    _wasCurrent = current;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      setState(_replay);
    }
  }

  @override
  void didUpdateWidget(DayOrbitCard old) {
    super.didUpdateWidget(old);
    if (old.hour == widget.hour && old.minute == widget.minute) return;
    final t = Curves.easeOutCubic.transform(_intro.value);
    final curHour = (_hourFrom + (_hourTo - _hourFrom) * t) % 1;
    final curMin = (_minFrom + (_minTo - _minFrom) * t) % 1;
    _hourFrom = curHour;
    _minFrom = curMin;
    _hourTo = _hourTurn(widget.hour, widget.minute);
    if (_hourTo < _hourFrom) _hourTo += 1;
    _minTo = widget.minute / 60;
    if (_minTo <= _minFrom) _minTo += 1;
    _intro.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _intro.dispose();
    super.dispose();
  }

  Color get _accent => switch (widget.state) {
        'reported' => _OrbitColors.teal,
        'waiting' => _OrbitColors.amber,
        _ => _OrbitColors.slate,
      };

  /// 테두리 호·상태 표식 원의 색 — 보고 전(예정·대기 중)은 검정 계통, 보고 후는 상태 색(2026-12-12 사용자 요청).
  /// 다크 모드는 어두운 바탕에서 검정이 보이지 않아 기존 상태 색을 그대로 쓴다.
  Color get _ring => widget.state == 'reported' || _OrbitColors.dark ? _accent : _OrbitColors.ink;

  @override
  Widget build(BuildContext context) {
    // 배경 없는 구성(2026-12-12): 위 줄은 왼쪽 궤도 / 오른쪽 상태 문구, 아래 줄은 카드 폭 전체의
    // 시각 변경 버튼. 버튼을 궤도 옆 좁은 칸에 두면 긴 언어(스페인어 "Todos los días a las 18:00"
    // 등)의 글자가 0.6배까지 줄어 아래로 내렸다 — 모든 언어가 같은 배치다.
    // 화면 맞춤으로 카드가 높아지면(높이가 정해지면) 위 줄이 남는 높이를 받아 궤도 원이 커진다(최대 150).
    final top = Row(
      children: [
        LayoutBuilder(builder: (context, box) {
          // 위·아래 여백 없이 줄 높이 그대로 — 시계 테두리가 다른 박스와 같은 간격에 닿게(2026-12-12)
          final dial = box.maxHeight.isFinite ? box.maxHeight.clamp(92.w, 150.w) : 92.w;
          return SizedBox(
            width: dial,
            height: dial,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _OrbitPainter(
                  intro: _intro,
                  state: widget.state,
                  hourFrom: _hourFrom,
                  hourTo: _hourTo,
                  minFrom: _minFrom,
                  minTo: _minTo,
                  accent: _accent,
                  ring: _ring,
                ),
              ),
            ),
          );
        }),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 다국어: 모든 언어가 한국어와 같은 한 줄 — 길면 글자만 줄인다(OneLineText)
              OneLineText(
                widget.title,
                style: AppTextTheme.labelSmall(color: AppColors.onSurfaceVariant, fw: FontWeight.w600),
              ),
              SizedBox(height: 1.h),
              OneLineText(
                widget.body,
                style: AppTextTheme.bodyLarge(color: AppColors.onSurface, fw: FontWeight.w800),
              ),
            ],
          ),
        ),
      ],
    );
    final pill = _SchedulePill(time: widget.heartbeatTime, onTap: widget.onScheduleTap);
    return LayoutBuilder(builder: (context, box) {
      if (!box.maxHeight.isFinite) {
        return Column(mainAxisSize: MainAxisSize.min, children: [top, SizedBox(height: AppSpacing.vmd), pill]);
      }
      return Column(children: [Expanded(child: top), SizedBox(height: AppSpacing.vmd), pill]);
    });
  }
}

/// 12시간 시계(2026-12-12) — 시침·분침이 예약 시각(보고 후에는 보고된 시각)을 가리키고,
/// 시침이 가리키는 테두리 자리에 상태 표식(예정 검정 원·다크는 흰 원 / 보고 완료 체크 / 대기 중 느낌표)을 둔다.
class _OrbitPainter extends CustomPainter {
  _OrbitPainter({
    required this.intro,
    required this.state,
    required this.hourFrom,
    required this.hourTo,
    required this.minFrom,
    required this.minTo,
    required this.accent,
    required this.ring,
  }) : super(repaint: intro);

  final Animation<double> intro;
  final String state;
  final double hourFrom, hourTo, minFrom, minTo;

  /// 바늘 색
  final Color accent;

  /// 테두리 호·상태 표식 원의 색
  final Color ring;

  static double _angle(double turn) => turn * 2 * math.pi - math.pi / 2;
  static Offset _dir(double a) => Offset(math.cos(a), math.sin(a));

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final stroke = size.width * 0.065;
    // 테두리 바깥 선이 그림 칸 끝에 닿게 한다 — 박스 사이 간격이 시계에서도 같게 보이도록(2026-12-12).
    // 상태 표식(테두리보다 굵다)은 칸 밖으로 조금 나가도 된다(잘리지 않는다).
    final r = size.width / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    final t = Curves.easeOutCubic.transform(intro.value);
    final hourTurn = hourFrom + (hourTo - hourFrom) * t;
    final minTurn = minFrom + (minTo - minFrom) * t;

    // 테두리 바탕
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = _OrbitColors.track,
    );

    // 12시부터 시침까지 차오르는 호 — 바늘과 함께 돈다
    final sweep = (hourTurn % 1) * 2 * math.pi;
    if (sweep > 0.001) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: 2 * math.pi,
            transform: const GradientRotation(-math.pi / 2),
            // 검정은 0.55로 옅게 하면 회색으로 보여 더 진하게 끝낸다
            colors: [ring.withValues(alpha: 0.08), ring.withValues(alpha: ring == _OrbitColors.ink ? 0.9 : 0.55)],
            stops: [0, (hourTurn % 1).clamp(0.05, 1.0)],
          ).createShader(rect),
      );
    }

    // 눈금 12칸(3시간마다 길게) + 숫자 12·3·6·9
    final tickPaint = Paint()
      ..color = _OrbitColors.tick
      ..strokeCap = StrokeCap.round;
    for (var h = 0; h < 12; h++) {
      final a = _angle(h / 12);
      final major = h % 3 == 0;
      final r0 = r - stroke * 0.95;
      final r1 = r0 - (major ? stroke * 0.6 : stroke * 0.3);
      tickPaint.strokeWidth = major ? 2 : 1.2;
      canvas.drawLine(c + _dir(a) * r0, c + _dir(a) * r1, tickPaint);
      if (major) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${h == 0 ? 12 : h}',
            style: TextStyle(fontSize: 8.sp, color: _OrbitColors.tick, fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c + _dir(a) * (r1 - 7.w) - Offset(tp.width / 2, tp.height / 2));
      }
    }

    // 바늘 — 분침(가늘고 길게), 시침(굵고 짧게, 상태 색)
    final hand = Paint()..strokeCap = StrokeCap.round;
    final ma = _angle(minTurn);
    canvas.drawLine(
      c,
      c + _dir(ma) * r * 0.62,
      hand
        ..color = AppColors.onSurface.withValues(alpha: 0.55)
        ..strokeWidth = stroke * 0.22,
    );
    final ha = _angle(hourTurn);
    canvas.drawLine(
      c,
      c + _dir(ha) * r * 0.42,
      hand
        ..color = accent
        ..strokeWidth = stroke * 0.38,
    );
    canvas.drawCircle(c, stroke * 0.42, Paint()..color = accent);
    canvas.drawCircle(c, stroke * 0.16, Paint()..color = Colors.white);

    // 상태 표식 — 시침이 가리키는 테두리 자리
    final sp = c + _dir(ha) * r;
    final dotR = stroke * 0.95;
    final show = Curves.easeOutBack.transform(((intro.value - 0.45) / 0.55).clamp(0.0, 1.0));
    if (show <= 0) return;

    canvas.drawCircle(
      sp,
      dotR * 1.35 * show,
      Paint()
        ..color = ring.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    // 다크 모드의 예정 표식만 흰 원 + 테두리 — 나머지는 ring 색으로 채운다
    final hollow = state == 'pending' && _OrbitColors.dark;
    canvas.drawCircle(sp, dotR * show, Paint()..color = hollow ? Colors.white : ring);
    if (hollow) {
      canvas.drawCircle(
        sp,
        dotR * show,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 0.22
          ..color = ring,
      );
    } else if (state != 'pending') {
      // 보고 완료 = 체크, 대기 중 = 느낌표 점
      final ink = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 0.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final u = dotR * 0.5 * show;
      if (state == 'reported') {
        canvas.drawPath(
          Path()
            ..moveTo(sp.dx - u, sp.dy + 0.05 * u)
            ..lineTo(sp.dx - 0.25 * u, sp.dy + 0.75 * u)
            ..lineTo(sp.dx + u, sp.dy - 0.65 * u),
          ink,
        );
      } else {
        canvas.drawLine(sp + Offset(0, -0.8 * u), sp + Offset(0, 0.25 * u), ink);
        canvas.drawCircle(sp + Offset(0, 0.85 * u), stroke * 0.1, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.state != state ||
      old.hourFrom != hourFrom ||
      old.hourTo != hourTo ||
      old.minFrom != minFrom ||
      old.minTo != minTo ||
      old.accent != accent ||
      old.ring != ring;
}

/// 버튼 테두리 — 채움 없이 그라데이션 선만 긋는다(움직이지 않는다).
class _OutlinePainter extends CustomPainter {
  _OutlinePainter({required this.colors, required this.radius, required this.width});

  final List<Color> colors;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)
            .createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.colors != colors || old.radius != radius || old.width != width;
}

/// 채움 없는 테두리 버튼 골격 — 시각 변경·안전 보고·긴급이 함께 쓴다.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.icon,
    required this.label,
    this.description,
    required this.colors,
    required this.accent,
    required this.enabled,
    required this.onPressed,
    required this.radius,
    required this.minHeight,
    this.busy = false,
    this.borderWidth = PaperStyle.line,
  });

  final IconData icon;
  final String label;

  /// null이면 이름 한 줄만
  final String? description;

  /// 테두리 그라데이션 색
  final List<Color> colors;

  /// 글자·아이콘 색
  final Color accent;
  final bool enabled;
  final bool busy;
  final VoidCallback onPressed;
  final double radius;
  final double minHeight;

  /// 테두리 두께 — 기본 0.4, 긴급 버튼만 1.2(2026-12-12 사용자 요청: 긴급 외 버튼 테두리를 가늘게)
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final off = !enabled || busy;
    final fg = off ? AppColors.textTertiary : accent;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    return CustomPaint(
      foregroundPainter: _OutlinePainter(
        colors: off ? [AppColors.outlineVariant, AppColors.outlineVariant] : colors,
        radius: radius,
        width: borderWidth,
      ),
      child: Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: shape,
          onTap: off ? null : onPressed,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              child: Row(
                children: [
                  Container(
                    width: 34.w,
                    height: 34.w,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: fg.withValues(alpha: 0.10)),
                    child: busy
                        ? Padding(
                            padding: EdgeInsets.all(9.w),
                            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                          )
                        : Icon(icon, size: 19.w, color: fg),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OneLineText(
                          label,
                          style: AppTextTheme.bodyLarge(
                            color: off ? AppColors.textTertiary : AppColors.onSurface,
                            fw: FontWeight.w800,
                          ),
                        ),
                        if (description != null) ...[
                          SizedBox(height: 1.h),
                          OneLineText(
                            description!,
                            style: AppTextTheme.labelSmall(
                              color: off ? AppColors.textTertiary : AppColors.onSurfaceVariant,
                              fw: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Icon(Icons.arrow_forward_rounded, size: 18.w, color: fg.withValues(alpha: 0.75)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 궤도 카드 아래 시각 변경 버튼 — 항상 활성(보고·긴급과 달리 게이팅하지 않는다).
class _SchedulePill extends StatelessWidget {
  const _SchedulePill({required this.time, required this.onTap});

  final String time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 카드 폭 전체를 쓰는 버튼 — 시계 아이콘을 문구 앞에 붙인다.
    // 두 줄 모두 모든 언어에서 한 줄 — 길면 글자만 줄어 버튼 모양·높이가 한국어와 같다.
    final radius = 14.r;
    final teal = _OrbitColors.teal;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
    return CustomPaint(
      foregroundPainter: _OutlinePainter(colors: [teal, _OrbitColors.tealDeep], radius: radius, width: PaperStyle.line),
      child: Material(
        color: Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: 48.h),
            child: Padding(
              padding: EdgeInsets.fromLTRB(10.w, 8.h, 8.w, 8.h),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 1.h),
                              child: Icon(Icons.schedule_rounded, size: 16.w, color: teal),
                            ),
                            SizedBox(width: 5.w),
                            Flexible(
                              child: OneLineText(
                                'heartbeat_daily_time'.trParams({'time': time}),
                                style: AppTextTheme.bodyMedium(color: AppColors.onSurface, fw: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2.h),
                        OneLineText(
                          'schedule_row_subtitle'.tr,
                          style: AppTextTheme.labelSmall(color: AppColors.onSurfaceVariant, fw: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Icon(Icons.tune_rounded, size: 18.w, color: teal.withValues(alpha: 0.8)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── 안전 보고 ─────────────────────────────────────────────────────────────

class PulseActionButton extends StatefulWidget {
  const PulseActionButton({
    super.key,
    required this.isReporting,
    required this.enabled,
    required this.onPressed,
    this.description,
  });

  final bool isReporting;
  final bool enabled;
  final VoidCallback onPressed;

  /// 설명 한 줄 — 주지 않으면 보호자에게 전한다는 문구
  final String? description;

  @override
  State<PulseActionButton> createState() => _PulseActionButtonState();
}

class _PulseActionButtonState extends State<PulseActionButton> {
  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    return _OutlineButton(
        icon: Icons.verified_user_rounded,
        label: widget.isReporting ? 'subject_home_report_loading'.tr : 'subject_home_report_button'.tr,
        description: widget.description ?? 'subject_home_report_desc'.tr,
        colors: dark ? const [Color(0xFF5ED6C4), Color(0xFF1FB39A)] : const [Color(0xFF00695C), Color(0xFF26B59C)],
        accent: _OrbitColors.teal,
        enabled: widget.enabled,
        busy: widget.isReporting,
        onPressed: widget.onPressed,
        radius: 18.r,
        minHeight: 56.h,
      );
  }
}

// ── 긴급 요청 ─────────────────────────────────────────────────────────────

class SosActionButton extends StatelessWidget {
  const SosActionButton({super.key, required this.isSending, required this.enabled, required this.onPressed});

  final bool isSending;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    return _OutlineButton(
      icon: Icons.volunteer_activism_rounded,
      label: isSending ? 'subject_home_emergency_loading'.tr : 'subject_home_emergency_button'.tr,
      description: 'subject_home_emergency_desc'.tr,
      colors: dark ? const [Color(0xFFFF6F86), Color(0xFFC23048)] : const [Color(0xFF8A1228), Color(0xFFD9425B)],
      accent: dark ? const Color(0xFFFF7A8F) : const Color(0xFFB0213A),
      enabled: enabled,
      busy: isSending,
      onPressed: onPressed,
      radius: 18.r,
      minHeight: 56.h,
      borderWidth: PaperStyle.lineStrong,
    );
  }
}

// ── 저장된 메시지 보내기(나를 위한 안부만 쓸 때 긴급 버튼 자리) ─────────────────

class MessageActionButton extends StatelessWidget {
  const MessageActionButton({super.key, required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    return _OutlineButton(
      icon: Icons.mail_outline_rounded,
      label: 'self_care_send_button'.tr,
      colors: dark ? const [Color(0xFF9FB0FF), Color(0xFF6C7FE0)] : const [Color(0xFF33439F), Color(0xFF5F73D8)],
      accent: GuardianPalette.accent,
      enabled: enabled,
      onPressed: onPressed,
      radius: 18.r,
      minHeight: 56.h,
      borderWidth: PaperStyle.lineStrong,
    );
  }
}

/// 한 줄 글자 — 칸보다 길면 줄바꿈·말줄임 대신 **글자 크기만 줄여** 한 줄에 맞춘다(2026-12-12).
/// 모든 언어가 한국어와 같은 디자인(줄 수·상자 높이)을 갖게 하려는 것이다.
class OneLineText extends StatelessWidget {
  const OneLineText(this.text, {super.key, required this.style, this.textAlign});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: textAlign == TextAlign.center
          ? Alignment.center
          : (rtl ? Alignment.centerRight : Alignment.centerLeft),
      child: Text(text, style: style, maxLines: 1, softWrap: false, textAlign: textAlign),
    );
  }
}
