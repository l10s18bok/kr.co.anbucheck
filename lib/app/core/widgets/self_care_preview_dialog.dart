import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';

/// 연락받을 분께 갈 메일을 그대로 보여 준다(제목 + 본문).
class SelfCarePreviewDialog {
  SelfCarePreviewDialog._();

  static Future<void> show(SelfCarePreview preview) => AppDialog.show<void>(
        GlassAlertDialog(
          icon: Icons.mail_outline_rounded,
          title: Text('self_care_preview_title'.tr),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(preview.subject, style: AppTextTheme.bodyLarge(color: GlassColors.title, fw: FontWeight.w700)),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: PaperStyle.box(radius: 14.r),
                child: Text(
                  preview.body,
                  style: AppTextTheme.bodyMedium(color: GlassColors.body).copyWith(height: 1.55),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Get.back<void>(), child: Text('common_confirm'.tr)),
          ],
        ),
      );
}
