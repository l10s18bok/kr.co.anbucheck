import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';

/// 새로운 대상자 추가 버튼 — 점선 테두리 + 원형 아이콘 + 텍스트
class AddSubjectButton extends StatelessWidget {
  final VoidCallback onTap;

  /// true면 세로를 줄인 컴팩트 형태(넓은 화면에서 광고 자리를 대신할 때). 논리 px 고정값을
  /// 써서 큰 화면의 `.h`/`.w` 스케일과 무관하게 높이가 예측되게 한다.
  final bool compact;

  /// true면 아이콘과 글자를 한 줄로 놓은 얇은 형태(분할 화면 왼쪽 pane처럼 세로가 모자랄 때).
  final bool slim;

  const AddSubjectButton({
    super.key,
    required this.onTap,
    this.compact = false,
    this.slim = false,
  });

  @override
  Widget build(BuildContext context) {
    // 다크 모드에서는 테두리·아이콘·텍스트를 흰색으로 (어두운 배경에서 잘 보이도록)
    final dark = AppColors.isDark;
    return GestureDetector(
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: GuardianPalette.dash,
          radius: 14.r,
          dashWidth: 6,
          dashSpace: 4,
          strokeWidth: 1.5,
        ),
        // 높이가 정해져 오면(대시보드 화면 맞춤이 늘이거나 줄인 높이) 여백 없이 그 높이 가운데에 내용을 두고,
        // 그래도 모자라면 내용을 줄인다(넘치지 않게). 아니면 원래대로 위아래 여백만큼의 높이.
        child: LayoutBuilder(
          builder: (context, c) => c.hasBoundedHeight
              ? Container(
                  width: double.infinity,
                  alignment: Alignment.center,
                  child: FittedBox(fit: BoxFit.scaleDown, child: _content(dark)),
                )
              : Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: slim ? 14 : (compact ? 22 : 20.h)),
                  child: _content(dark),
                ),
        ),
      ),
    );
  }

  Widget _content(bool dark) {
    return slim
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add,
                        size: 20,
                        color: dark ? Colors.white : AppColors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Text(
                      'add_subject_button'.tr,
                      style: AppTextTheme.bodyMedium(
                        color: dark ? Colors.white : AppColors.textSecondary,
                        fw: FontWeight.w500,
                      ),
                    ),
                  ],
                )
              : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: compact ? 32 : 36.w,
                height: compact ? 32 : 36.w,
                decoration: BoxDecoration(
                  color: PaperStyle.iconTint(GuardianPalette.accent), // 종이 디자인 아이콘 원(2026-12-12)
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.add,
                    size: 20.w,
                    color: GuardianPalette.accent),
              ),
              SizedBox(height: compact ? 6 : 10.h),
              Text(
                'add_subject_button'.tr,
                style: AppTextTheme.bodyMedium(
                  color: dark ? Colors.white : AppColors.textSecondary,
                  fw: FontWeight.w500,
                ),
              ),
            ],
          );
  }
}

/// 제목 줄용 작은 추가 버튼 — 점선 테두리 + `+` 아이콘 + 텍스트.
/// 넓은 화면·폴더블 접힘·분할 왼쪽 pane에서 [AddSubjectButton](큰 점선 박스) 대신 쓴다.
/// 테두리는 반투명(큰 박스와 같은 점선 톤, 조금 더 연하게).
class AddSubjectChipButton extends StatelessWidget {
  final VoidCallback onTap;

  const AddSubjectChipButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBorderPainter(
          color: GuardianPalette.dash,
          radius: 10,
          dashWidth: 5,
          dashSpace: 3.5,
          strokeWidth: 1.2,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 20, color: GuardianPalette.accent),
              const SizedBox(width: 6),
              Text(
                'add_subject_button'.tr,
                // 원래 제목 줄 버튼과 같은 글자색(기본값 textSecondary — 다크는 #B0B0B0).
                style: AppTextTheme.bodyMedium(fw: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double dashWidth;
  final double dashSpace;
  final double strokeWidth;

  _DashedBorderPainter({
    required this.color,
    required this.radius,
    this.dashWidth = 6,
    this.dashSpace = 4,
    this.strokeWidth = 1.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Radius.circular(radius),
      ));

    final dashedPath = Path();
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = distance + dashWidth;
        dashedPath.addPath(
          metric.extractPath(distance, end.clamp(0, metric.length)),
          Offset.zero,
        );
        distance = end + dashSpace;
      }
    }
    canvas.drawPath(dashedPath, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
