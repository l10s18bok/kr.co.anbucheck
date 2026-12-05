import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 다크모드 상태 관리 서비스
/// SharedPreferences로 사용자 설정 영구 저장
///
/// ⚠️ 앱의 밝기는 **이 스위치 하나**가 정한다 — 휴대폰 시스템 다크 모드를 따르지 않는다.
/// 글자색(`AppColors`·`GlassColors`)이 이 값을 보므로 Material 테마도 `themeMode`로 같은 값을
/// 따라야 한다. 시스템을 따르게 두면(`ThemeMode.system`) 저녁에 시스템이 어두워질 때 다이얼로그·
/// 시간 선택 창 바탕만 어두워지고 글자는 밝은 화면용 진한 색으로 남아 안 보인다(2026-12-05 확인).
/// `Get.changeTheme`은 `darkTheme`이 있으면 테마 칸만 바꾸고 모드는 그대로라 쓰지 않는다.
class ThemeService extends GetxService {
  static const _key = 'isDarkMode';

  final isDarkMode = false.obs;

  ThemeMode get themeMode => isDarkMode.value ? ThemeMode.dark : ThemeMode.light;

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    isDarkMode.value = prefs.getBool(_key) ?? false;
    Get.changeThemeMode(themeMode);
  }

  Future<void> toggle() async {
    isDarkMode.value = !isDarkMode.value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, isDarkMode.value);
    Get.changeThemeMode(themeMode);
    Get.forceAppUpdate();
  }
}
