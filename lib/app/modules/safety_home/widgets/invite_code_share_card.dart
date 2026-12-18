import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/day_orbit_widgets.dart';
import 'package:get/get.dart';

/// 안전 코드 표시 + 복사/공유 히어로 카드 — S/G+S 공통
///
/// 화면의 주인공이므로 딥 블루 그라데이션으로 채워 시선을 먼저 잡는다.
///
/// **Teal을 쓰지 않는 이유**: 주 버튼(안전 보고하기)이 브랜드 Teal 솔리드라
/// 같은 계열을 쓰면 "정보 카드"와 "버튼"이 다시 한 덩어리로 읽힌다. 색상 계열
/// 자체를 갈라 두면 채움 방식이 비슷해도 역할이 즉시 구분된다.
///
/// 보호자 모드 Indigo(#4355B9)와도 일부러 거리를 둔 네이비~아주르 계열이다 —
/// 대상자 화면에서 보호자 모드 색을 그대로 쓰면 모드 구분이 흐려진다.
///
/// 카드 내부의 복사/공유만 원형 아이콘 버튼으로 눌리는 요소임을 드러낸다.
///
/// 2026-12-12 사용자 요청: 채움 없이 **투명 배경 + 네이비~아주르 테두리**만 남기고, 배경 원 두 개는
/// 비슷하지만 조금 다른 파랑으로 옅게 채운다(움직이지 않는다). 글자는 화면의 다른 글자처럼 검정 계열.
/// 위 네이비~아주르 계열 이유는 이제 테두리·원·아이콘 색에 그대로 적용된다.
class InviteCodeShareCard extends StatefulWidget {
  final String inviteCode;
  final bool isDark;
  final VoidCallback onCopy;
  final VoidCallback onShare;

  /// [안전 코드 삭제] — 있을 때만 코드 밑에 투명 배경·테두리 버튼으로 둔다(2026-12-18 사용자 결정: 카드와 시계 사이에
  /// 따로 두면 화면 비율이 깨져 카드 **안**에 넣는다). 보호자가 겸하는 경우(G+S)만 넘긴다.
  final VoidCallback? onDelete;

  const InviteCodeShareCard({
    super.key,
    required this.inviteCode,
    required this.isDark,
    required this.onCopy,
    required this.onShare,
    this.onDelete,
  });

  @override
  State<InviteCodeShareCard> createState() => _InviteCodeShareCardState();
}

class _InviteCodeShareCardState extends State<InviteCodeShareCard> {
  String get inviteCode => widget.inviteCode;
  bool get isDark => widget.isDark;
  VoidCallback get onCopy => widget.onCopy;
  VoidCallback get onShare => widget.onShare;

  @override
  Widget build(BuildContext context) {
    final hasCode = inviteCode.isNotEmpty;
    final radius = BorderRadius.circular(16.r);
    final blue = _blue(isDark);

    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: blue, width: PaperStyle.line),
        ),
        child: Stack(
          // 화면 맞춤으로 카드가 높아지면 내용은 세로 가운데에 둔다.
          alignment: AlignmentDirectional.centerStart,
          children: [
            // 원형 액센트 — 테두리와 비슷하지만 조금 다른 색으로 안을 옅게 채운다(ClipRRect로 카드 밖은
            // 잘려나감). 움직이지 않는다.
            // 터치는 통과(IgnorePointer).
            Positioned(
              right: -34.w,
              top: -32.w,
              child: IgnorePointer(child: _accentCircle(132.w, blue, _fillA(isDark))),
            ),
            Positioned(
              right: 76.w,
              bottom: -56.w,
              child: IgnorePointer(child: _accentCircle(118.w, blue, _fillB(isDark))),
            ),
            Padding(
              // 좌우 여백은 반드시 같은 값을 쓴다 — 우측만 좁히면 아이콘 버튼은
              // 여유로워지지만 그 아래 큰 코드 텍스트가 카드 모서리에 붙어 보인다.
              padding: EdgeInsets.fromLTRB(
                AppSpacing.sp4,
                AppSpacing.md,
                AppSpacing.sp4,
                AppSpacing.lg,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        // 말줄임 대신 한 줄 그대로 축소 — 좁은 화면에서도 글자가 잘리지 않게
                        child: OneLineText(
                          'SAFETY SHARE CODE',
                          style: AppTextTheme.labelSmall(
                            color: AppColors.onSurfaceVariant,
                            fw: FontWeight.w700,
                          ).copyWith(letterSpacing: 1.4),
                        ),
                      ),
                      _CircleIconButton(
                        icon: Icons.copy_rounded,
                        color: blue,
                        onTap: onCopy,
                      ),
                      SizedBox(width: AppSpacing.sm),
                      _CircleIconButton(
                        icon: Icons.share_rounded,
                        color: blue,
                        onTap: onShare,
                      ),
                    ],
                  ),
                  SizedBox(height: AppSpacing.vsm),
                  // 긴 코드/큰 글씨 접근성에서도 줄바꿈 없이 축소되도록 FittedBox
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hasCode ? inviteCode : '---  ----',
                        style: TextStyle(
                          fontSize: 36.sp,
                          fontWeight: FontWeight.w800,
                          color: hasCode
                              ? AppColors.onSurface
                              : AppColors.onSurface.withValues(alpha: 0.3),
                          letterSpacing: 3,
                          height: 1.1,
                        ),
                      ),
                    ),
                  ),
                  if (widget.onDelete != null && hasCode) ...[
                    SizedBox(height: AppSpacing.vsm),
                    _DeleteCodeButton(onTap: widget.onDelete!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 테두리·원·아이콘 색 — 예전 카드 채움색(네이비~아주르)에서 가져왔다.
  static Color _blue(bool dark) => dark ? const Color(0xFF7DB7E8) : const Color(0xFF1D6FA5);

  /// 원 채움색 — 테두리 파랑과 같은 계열에서 하나는 하늘색 쪽, 하나는 남색 쪽으로 살짝 비켜 둔다.
  /// 반투명으로 칠하면 노란 화면 바탕과 섞여 탁한 회녹색이 되므로 불투명한 옅은 색을 쓴다.
  static Color _fillA(bool dark) => dark ? const Color(0xFF15304A) : const Color(0xFFDCEBF8);
  static Color _fillB(bool dark) => dark ? const Color(0xFF1C2346) : const Color(0xFFE3E6F7);

  Widget _accentCircle(double size, Color line, Color fill) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: fill,
      shape: BoxShape.circle,
      border: Border.all(color: line.withValues(alpha: 0.25), width: 1.2),
    ),
  );
}

/// [안전 코드 삭제] — 투명 배경 + 얇은 테두리(2026-12-18 사용자 결정). 실수로 누르지 않게 화면의 다른 버튼보다
/// 눈에 덜 띄는 회색 계열로 두고, 보이는 높이는 낮아도 누르는 영역은 48dp를 지킨다(디자인 규칙 — 64px 최소 높이는
/// 카드 비율을 깨서 이 버튼에는 적용하지 않는다).
class _DeleteCodeButton extends StatelessWidget {
  final VoidCallback onTap;

  const _DeleteCodeButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = AppColors.onSurfaceVariant;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.6), width: PaperStyle.line),
        shape: const StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        minimumSize: Size(0, 32.h),
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.compact,
      ),
      child: Text(
        'gs_delete_button'.tr,
        style: AppTextTheme.labelSmall(color: color, fw: FontWeight.w600),
      ),
    );
  }
}

/// 카드 위의 원형 아이콘 버튼 (복사/공유) — 채움 없이 테두리만
class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: CircleBorder(side: BorderSide(color: color, width: PaperStyle.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36.w,
          height: 36.w,
          child: Icon(icon, size: 18.w, color: color),
        ),
      ),
    );
  }
}
