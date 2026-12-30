import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';

/// 나를 위한 안부 그만두기 확인 창 — 연결 화면의 내 카드와 수정 화면이 함께 쓴다.
class SelfCareStopDialog {
  SelfCareStopDialog._();

  /// [solo] 다른 사람에게 연락하지 않는 사람 — 지울 연락처와 글이 없어 제목만 묻는다.
  static Future<bool> ask({required bool solo}) async {
    final ok = await AppDialog.show<bool>(
      GlassAlertDialog(
        tone: GlowTone.danger,
        title: Text('self_care_stop_title'.tr),
        content: solo ? null : Text('self_care_stop_body'.tr),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: Text('common_cancel'.tr)),
          TextButton(onPressed: () => Get.back(result: true), child: Text('self_care_stop_confirm'.tr)),
        ],
      ),
    );
    return ok == true;
  }
}
