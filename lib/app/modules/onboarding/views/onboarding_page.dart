import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/modules/onboarding/controllers/onboarding_controller.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_show.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_text.dart';

/// 온보딩 페이지
/// 단계마다 실제 앱 위젯으로 만든 움직이는 소개(그림 자리) + 제목·설명
class OnboardingPage extends GetWidget<OnboardingController> {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            // 페이지 콘텐츠 (일러스트 상단 60% + 텍스트 하단)
            Expanded(
              child: PageView.builder(
                controller: controller.pageController,
                onPageChanged: controller.onPageChanged,
                itemCount: controller.totalPages,
                itemBuilder: (context, index) {
                  final step = controller.steps[index];
                  return Obx(() => _OnboardingStep(
                        visual: step.visual,
                        title: step.titleKey.tr,
                        description: step.descKey.tr,
                        active: controller.currentPage == index,
                      ));
                },
              ),
            ),

            // 하단 영역 (인디케이터 + 버튼)
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.horizontalMargin,
              ),
              // 넓은 창에서 [다음] 버튼이 화면 끝까지 길어지지 않게 폭 제한(폰은 이보다 좁아 무관).
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  // 페이지 인디케이터
                  Obx(() => _PageIndicator(
                        currentPage: controller.currentPage,
                        totalPages: controller.totalPages,
                      )),
                  SizedBox(height: AppSpacing.vsp6),

                  // 메인 버튼
                  SizedBox(
                    width: double.infinity,
                    height: 56.h,
                    child: Obx(() {
                      final isLastPage = controller.currentPage ==
                          controller.totalPages - 1;
                      return ElevatedButton(
                        onPressed: controller.nextPage,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.seniorPrimary,
                          foregroundColor: AppColors.seniorOnPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          isLastPage ? 'common_start'.tr : 'common_next'.tr,
                          style: AppTextTheme.labelLarge(
                            color: AppColors.seniorOnPrimary,
                          ),
                        ),
                      );
                    }),
                  ),
                  SizedBox(height: AppSpacing.vlg),
                ],
              ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 온보딩 각 스텝
/// 상단 60%: 일러스트 / 하단 40%: 텍스트
class _OnboardingStep extends StatelessWidget {
  final OnboardingVisual visual;
  final String title;
  final String description;

  /// 지금 보고 있는 단계인가 — 그때만 재생한다.
  final bool active;

  const _OnboardingStep({
    required this.visual,
    required this.title,
    required this.description,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    // 넓고 낮은 화면(펼친 폴더블 가로 등)은 세로로 쌓으면 일러스트 영역이 너무 낮아 목업이 잘리고
    // 위 여백도 없다 → 좌우로 나눈다(왼쪽 일러스트 · 오른쪽 글). 판단은 창 크기만으로 — 폰은 세로라 해당 없음.
    final size = MediaQuery.sizeOf(context);
    if (size.width >= 600 && size.width > size.height) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
        child: Row(
          children: [
            Expanded(
              // 무대는 정해진 비율로 그려 칸에 맞춰 통째로 줄고 는다 — 칸이 좁거나 낮아도 구도가 같다.
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 12),
                child: OnboardingShow(visual: visual, active: active),
              ),
            ),
            const SizedBox(width: 32),
            Expanded(
              child: Center(
                child: OnboardingText(
                  title: title,
                  description: description,
                  titleStyle: AppTextTheme.headlineLarge(),
                  descriptionStyle: AppTextTheme.bodyLarge(color: AppColors.textSecondary),
                  gap: AppSpacing.vlg,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
      child: Column(
        children: [
          // 상단 그림 영역 (60%) — 무대는 정해진 비율로 그려 이 자리에 맞춰 통째로 줄고 는다.
          // 낮은 화면·접힌 폴더블에서도 넘치거나 스크롤되지 않는다.
          Expanded(
            flex: 6,
            child: Padding(
              padding: EdgeInsets.only(top: AppSpacing.vlg),
              child: OnboardingShow(visual: visual, active: active),
            ),
          ),

          // 하단 텍스트 영역 (40%)
          // 좁은 화면·긴 번역은 글자를 조금 줄여 맞추고, 큰글씨 설정에서 넘치면 밀어서 본다.
          Expanded(
            flex: 4,
            child: OnboardingText(
              title: title,
              description: description,
              titleStyle: AppTextTheme.headlineLarge(),
              descriptionStyle: AppTextTheme.bodyLarge(color: AppColors.textSecondary),
              gap: AppSpacing.vlg,
              top: AppSpacing.vlg,
            ),
          ),
        ],
      ),
    );
  }
}

/// 페이지 인디케이터 (애니메이션 적용)
class _PageIndicator extends StatelessWidget {
  final int currentPage;
  final int totalPages;

  const _PageIndicator({
    required this.currentPage,
    required this.totalPages,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(totalPages, (index) {
        final isActive = index == currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          margin: EdgeInsets.symmetric(horizontal: 4.w),
          width: isActive ? 28.w : 8.w,
          height: 8.w,
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.seniorPrimary
                : AppColors.seniorPrimary.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4.r),
          ),
        );
      }),
    );
  }
}
