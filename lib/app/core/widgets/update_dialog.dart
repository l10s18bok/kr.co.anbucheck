import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// 버전 업데이트 다이얼로그 — 눈에 띄도록 진한 남색 카드 + 움직이는 히어로(2026-12-11).
///
/// 다이얼로그 뒤가 흰 계열(스플래시)이라 기존 글래스 카드(밝은 반투명)로는 묻혔다. 카드 자체를 진한
/// 그라데이션으로 칠하고 글자는 밝게 쓴다 — 라이트·다크 모드와 무관하게 같은 모양이다.
/// · 히어로: 앱 아이콘 + 퍼지는 빛 고리 + 통통 튀는 업데이트 화살표 + 위로 떠오르는 빛 입자
/// · [업데이트]: 민트→보라 그라데이션 + 빛이 지나가는 반짝임 / [나중에](일반 업데이트만): 은은한 글자
/// 문구는 기존 키(update_*)를 호출부가 넘긴다 — 이 위젯은 모양만 갖는다.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.title,
    required this.message,
    required this.updateLabel,
    required this.onUpdate,
    this.laterLabel,
    this.onLater,
  });

  final String title;
  final String message;
  final String updateLabel;
  final VoidCallback onUpdate;

  /// null이면(강제 업데이트) [나중에] 버튼을 그리지 않는다.
  final String? laterLabel;
  final VoidCallback? onLater;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> with TickerProviderStateMixin {
  // 등장(한 번) — 살짝 작게 시작해 튀어나오듯 커진다.
  late final AnimationController _entry =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..forward();
  // 반복 — 빛 고리·화살표·입자·버튼 반짝임이 모두 이 한 시계를 쓴다(주기당 정수 바퀴라 경계에서 튀지 않음).
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  static const _cardTop = Color(0xFF2E3C9E);
  static const _cardBottom = Color(0xFF111735);
  static const _mint = Color(0xFF70F5E2);
  static const _violet = Color(0xFF9AA5FF);

  @override
  void dispose() {
    _entry.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(32);
    final entry = CurvedAnimation(parent: _entry, curve: Curves.easeOutBack);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: AnimatedBuilder(
          animation: _entry,
          builder: (context, child) => Opacity(
            opacity: _entry.value.clamp(0.0, 1.0),
            child: Transform.scale(scale: 0.82 + 0.18 * entry.value, child: child),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              // 그림자 대신 남색 빛 번짐(Tonal) — 흰 배경 위에서 카드가 떠 보이게
              boxShadow: [
                BoxShadow(color: _cardTop.withValues(alpha: 0.45), blurRadius: 48, offset: const Offset(0, 18)),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_cardTop, _cardBottom],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(painter: _ParticlePainter(_loop)),
                      ),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(26, 8, 26, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(height: 170, child: _Hero(loop: _loop)),
                          Text(
                            widget.title,
                            textAlign: TextAlign.center,
                            style: AppTextTheme.headlineSmall(color: Colors.white, fw: FontWeight.w800),
                          ),
                          const SizedBox(height: 10),
                          // 본문은 모두 왼쪽 정렬(2026-12-12 사용자 결정) — 제목만 가운데.
                          // 한 줄짜리도 가운데로 몰리지 않게 폭을 채운다.
                          SizedBox(
                            width: double.infinity,
                            child: Text(
                              widget.message,
                              textAlign: TextAlign.start,
                              style: AppTextTheme.bodyMedium(color: Colors.white.withValues(alpha: 0.78)),
                            ),
                          ),
                          const SizedBox(height: 26),
                          _UpdateButton(label: widget.updateLabel, onTap: widget.onUpdate, loop: _loop),
                          if (widget.laterLabel != null) ...[
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 48,
                              width: double.infinity,
                              child: TextButton(
                                onPressed: widget.onLater,
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white.withValues(alpha: 0.62),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  widget.laterLabel!,
                                  style: AppTextTheme.bodyMedium(
                                    color: Colors.white.withValues(alpha: 0.62),
                                    fw: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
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
  }
}

/// 히어로 — 앱 아이콘 + 퍼지는 빛 고리 3개 + 오른쪽 위 업데이트 화살표 배지(통통 튐).
class _Hero extends StatelessWidget {
  const _Hero({required this.loop});

  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final t = loop.value;
        // 배지: 한 주기에 두 번 튀어 오른다(정수 바퀴)
        final bounce = (math.sin(t * 4 * math.pi)).abs();
        // 아이콘: 아주 살짝 숨 쉬듯
        final breathe = 1 + 0.035 * math.sin(t * 2 * math.pi);
        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(size: const Size(170, 170), painter: _RingPainter(t)),
            Transform.scale(
              scale: breathe,
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: _UpdateDialogState._mint.withValues(alpha: 0.35),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset('assets/icon/app_icon_512.png', fit: BoxFit.cover),
                ),
              ),
            ),
            Positioned(
              right: 0,
              left: 96,
              top: 34 - 12 * bounce,
              child: Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_UpdateDialogState._mint, _UpdateDialogState._violet],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _UpdateDialogState._mint.withValues(alpha: 0.5),
                        blurRadius: 14,
                        offset: Offset(0, 4 + 6 * (1 - bounce)),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.arrow_upward_rounded, color: Color(0xFF1A1C1C), size: 24),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 아이콘 뒤에서 퍼져 나가며 사라지는 빛 고리 3개(위상 1/3씩 차이).
class _RingPainter extends CustomPainter {
  _RingPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    // 아이콘 뒤 은은한 빛 덩어리
    canvas.drawCircle(
      c,
      62,
      Paint()
        ..shader = RadialGradient(colors: [
          _UpdateDialogState._mint.withValues(alpha: 0.22),
          _UpdateDialogState._mint.withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(center: c, radius: 62)),
    );
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1.0;
      final r = 48 + 38 * p;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * (1 - p) + 0.4
        ..color = Color.lerp(_UpdateDialogState._mint, _UpdateDialogState._violet, p)!
            .withValues(alpha: 0.55 * (1 - p));
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}

/// 카드 전체에 위로 천천히 떠오르는 빛 입자 — 고정 시드라 매번 같은 자리에서 시작한다.
class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.loop) : super(repaint: loop);

  final Animation<double> loop;

  static final List<List<double>> _seeds = () {
    final rnd = math.Random(7);
    // [x(0~1), 시작 y(0~1), 크기, 속도(주기당 바퀴 1~2, 정수), 흔들림 위상]
    return List.generate(
      22,
      (_) => [rnd.nextDouble(), rnd.nextDouble(), 1.2 + rnd.nextDouble() * 2.2, 1.0 + rnd.nextInt(2), rnd.nextDouble()],
    );
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    for (final s in _seeds) {
      final y = (s[1] - t * s[3]) % 1.0;
      final x = s[0] + 0.015 * math.sin((t * s[3] + s[4]) * 2 * math.pi);
      // 위로 갈수록, 아래 끝에서 막 생길 때 흐리게
      final fade = math.sin(y * math.pi);
      final paint = Paint()
        ..color = (s[4] > 0.5 ? _UpdateDialogState._mint : Colors.white).withValues(alpha: 0.32 * fade);
      canvas.drawCircle(Offset(x * size.width, y * size.height), s[2], paint);
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => false;
}

/// [업데이트] — 그라데이션 알약 버튼 + 주기마다 빛이 왼쪽에서 오른쪽으로 한 번 지나간다.
class _UpdateButton extends StatelessWidget {
  const _UpdateButton({required this.label, required this.onTap, required this.loop});

  final String label;
  final VoidCallback onTap;
  final Animation<double> loop;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(32));
    return SizedBox(
      height: 64, // 디자인 시스템 최소 버튼 높이
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            colors: [_UpdateDialogState._mint, _UpdateDialogState._violet],
          ),
          boxShadow: [
            BoxShadow(
              color: _UpdateDialogState._mint.withValues(alpha: 0.35),
              blurRadius: 22,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // 반짝임 — 주기의 앞 45% 동안만 지나가고 나머지는 쉰다
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: loop,
                      builder: (context, _) {
                        final p = (loop.value / 0.45).clamp(0.0, 1.0);
                        if (p >= 1) return const SizedBox.shrink();
                        return FractionalTranslation(
                          translation: Offset(-1.2 + 2.4 * p, 0),
                          child: Transform.rotate(
                            angle: 0.35,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  Colors.white.withValues(alpha: 0),
                                  Colors.white.withValues(alpha: 0.55),
                                  Colors.white.withValues(alpha: 0),
                                ]),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.system_update_rounded, color: Color(0xFF1A1C1C), size: 22),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextTheme.bodyLarge(color: const Color(0xFF1A1C1C), fw: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
