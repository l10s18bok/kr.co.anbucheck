import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/safety_card_highlight.dart';

/// 안부 확인 상태 카드 — 보고 완료 / 보고 예정 / 보고 대기 중
/// state: 'reported' | 'pending' | 'waiting'
///
/// **정보 카드**이므로 버튼 언어(진한 솔리드 채움)를 절대 쓰지 않는다.
/// 흰 배경 + 좌측 4px 상태 액센트 바 + 원형 아이콘 배지로 구성해
/// "읽는 것"임을 드러낸다. 이전에는 연녹색 톤 박스였는데 같은 톤을 쓰던
/// 시각 변경 버튼과 구분되지 않아 흰 카드로 분리했다.
///
/// **알림 탭 강조**([SafetyCardHighlight], 2026-12-01): 안부 홈으로 가는 알림을 탭해 들어오면
/// 다이얼로그 대신 이 카드를 한 번 강조한다 — 테두리가 켜지고, 정상은 튀어오름·실패는 좌우 흔들림,
/// 끝나면 테두리가 꺼져 원래(테두리 없는) 모습으로 돌아간다. 평소 진입에는 움직이지 않는다.
/// 테두리는 1px 구분선이 아니라 잠깐 켜지는 2.5px 강조라 디자인 규칙(1px 실선 금지)과 충돌하지 않는다.
class CheckStateCard extends StatefulWidget {
  final String state;
  final String title;
  final String body;
  final bool isDark;

  const CheckStateCard({
    super.key,
    required this.state,
    required this.title,
    required this.body,
    required this.isDark,
  });

  @override
  State<CheckStateCard> createState() => _CheckStateCardState();
}

/// ⚠️ 정리 순서·가드를 지울 것 — 강조 도중 뒤로 가기·화면 이탈·앱 백그라운드·스와이프 킬에서
/// 에러가 나지 않게 하는 장치들이다(2026-12-01 사용자 요청):
///   - `dispose()`에서 **애니메이션 컨트롤러를 `super.dispose()`보다 먼저** 정리한다. 반대 순서면
///     "SingleTickerProviderStateMixin was disposed with an active Ticker" 단언이 터진다.
///   - 시작 지연 [Timer]는 dispose·백그라운드 전환 때 취소한다(취소 안 하면 사라진 위젯에서 발화).
///   - 지연 뒤·요청 수신 때마다 `mounted`를 확인하고, 이 화면이 맨 위가 아니면 재생하지 않는다.
///   - 앱이 백그라운드로 가면 강조를 즉시 멈추고 원래 모습으로 되돌린다(돌아왔을 때 반쯤 남은
///     강조가 이어지지 않게).
///   - `forward()`의 Future는 기다리지 않는다 — 멈춤·정리 시 완료되지 않을 뿐 에러를 내지 않는다.
///   - 스와이프 킬은 프로세스가 끝나므로 정리할 것이 없다. 요청은 메모리에만 있어 다음 실행에 남지 않는다.
class _CheckStateCardState extends State<CheckStateCard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _duration = Duration(milliseconds: 2100); // 12-01 사용자 요청으로 1.6초 → 2.1초

  /// 화면 전환(push 애니메이션)이 끝난 뒤 시작한다.
  static const _startDelay = Duration(milliseconds: 400);

  // initState에서 만든다 — 지연 생성(late 초기화식)이면 dispose 안에서 처음 만들어질 수 있고,
  // 그때 ticker가 비활성 위젯의 TickerMode를 조회해 단언이 터진다.
  late final AnimationController _ctrl;
  Timer? _startTimer;
  bool _ok = true;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: _duration);
    WidgetsBinding.instance.addObserver(this);
    SafetyCardHighlight.request.addListener(_onRequest);
    // 요청이 카드보다 먼저 와 있을 수 있다(G+S: 대시보드 컨트롤러가 전송을 끝낸 뒤 안부 홈이 그려짐).
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRequest());
  }

  void _onRequest() {
    if (!mounted || SafetyCardHighlight.request.value == null) return;
    final r = SafetyCardHighlight.take();
    if (r == null) return;
    _ok = r.ok;
    _reset();
    _startTimer = Timer(_startDelay, _start);
  }

  void _start() {
    _startTimer = null;
    if (!mounted) return;
    // 다른 화면이 위를 덮었거나 이 화면이 닫히는 중이면 재생하지 않는다.
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    _ctrl.forward(from: 0);
  }

  /// 예약된 시작을 취소하고 강조를 원래(테두리 없음·제자리) 상태로 되돌린다.
  void _reset() {
    _startTimer?.cancel();
    _startTimer = null;
    if (_ctrl.isAnimating) _ctrl.stop();
    _ctrl.value = 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) _reset();
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _startTimer = null;
    SafetyCardHighlight.request.removeListener(_onRequest);
    WidgetsBinding.instance.removeObserver(this);
    _ctrl.dispose(); // ⚠️ super.dispose()보다 먼저
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final isDark = widget.isDark;
    final title = widget.title;
    final body = widget.body;
    final iconData = switch (state) {
      'reported' => Icons.check_rounded,
      'waiting' => Icons.hourglass_top_rounded,
      _ => Icons.schedule_rounded,
    };
    // 좌측 바·본문 텍스트 — 상태별 색으로 구분한다.
    final accent = switch (state) {
      'reported' =>
        isDark ? const Color(0xFF4DB6AC) : const Color(0xFF00685E),
      'waiting' =>
        isDark ? const Color(0xFFFFB74D) : const Color(0xFFE65100),
      _ => AppColors.textSecondary,
    };
    // 아이콘과 그 배지만 별도 색 — 상태와 무관하게 항상 무채색.
    // (좌측 바가 상태를 알려주므로 아이콘까지 상태별로 나눌 필요가 없다)
    // 순수 검정(#000000)은 디자인 시스템에서 금지 — onSurface(#1A1C1C)를 쓰며
    // 다크모드에서는 자동으로 밝은 색으로 뒤집힌다.
    final iconAccent = AppColors.onSurface;
    final radius = BorderRadius.circular(12.r);

    final card = ClipRRect(
      borderRadius: radius,
      child: Container(
        width: double.infinity,
        color: AppColors.surfaceContainerLowest,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 좌측 상태 액센트 바 (보호자 경고 카드와 동일한 표현 규칙)
              Container(width: 5.w, color: accent),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Container(
                        // 액션 버튼의 **아이콘**(24)만 한 지름 — 버튼 배지(40)와
                        // 같은 크기로 두면 정보 카드가 액션과 같은 무게로 읽힌다.
                        // 카드 높이는 텍스트 2줄(≈44)이 정하므로 이 값과 무관.
                        width: 28.w,
                        height: 28.w,
                        decoration: BoxDecoration(
                          // 핑크보다 한 단계 옅은 블러시 — 아이콘(무채색)과 대비는
                          // 유지하면서 카드 안에서 튀지 않는 수준.
                          // 테두리는 두지 않는다(버튼 전용 표식).
                          color: isDark
                              ? const Color(0xFFB71C1C).withValues(alpha: 0.22)
                              : const Color(0xFFFDECEC),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(iconData, size: 16.w, color: iconAccent),
                      ),
                      SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTextTheme.bodySmall(
                                  color: AppColors.textTertiary),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              body,
                              style: AppTextTheme.headlineSmall(
                                  color: accent, fw: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _ctrl,
      child: card,
      builder: (context, child) {
        final t = _ctrl.value;
        if (!_ctrl.isAnimating || t == 0) return child!;
        // 강조 색 — 정상은 '보고 완료' 액센트(Teal), 실패는 경고 빨강.
        // ⚠️ 이 builder 안에서 정한다. 바깥 build에서 정하면 요청이 온 뒤 카드가 다시 build되지 않아
        // 지난 값(정상=Teal)이 남는다(2026-12-01 에뮬레이터: 실패인데 흔들림 + Teal 테두리).
        final ringColor = _ok
            ? (isDark ? const Color(0xFF4DB6AC) : const Color(0xFF00685E))
            : (isDark ? const Color(0xFFEF5350) : const Color(0xFFC62828));
        // 테두리: 0~12% 켜짐 → 유지 → 80~100% 꺼짐
        final ring = t < 0.12 ? t / 0.12 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
        // 움직임 구간: 테두리가 켜진 뒤 시작
        final p = ((t - 0.12) / 0.55).clamp(0.0, 1.0);
        double dx = 0, dy = 0, scale = 1;
        if (_ok) {
          // 튀어오름 — 살짝 커지며 위로 떴다가 제자리
          final lift = math.sin(math.pi * p);
          scale = 1 + 0.045 * lift;
          dy = -6.h * lift;
        } else {
          // 좌우 흔들림 — 3번 왕복하며 잦아든다
          dx = math.sin(p * math.pi * 6) * 8.w * (1 - p);
        }
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(
            scale: scale,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(
                  color: ringColor.withValues(alpha: ring.clamp(0.0, 1.0)),
                  width: 2.5,
                ),
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
