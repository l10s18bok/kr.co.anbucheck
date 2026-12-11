import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 백그라운드 isolate용 알림 문자열 캐시
///
/// WorkManager/BGTask 콜백에서는 GetX `.tr`이 동작하지 않으므로,
/// 포그라운드에서 미리 번역 문자열을 SharedPreferences에 캐시한다.
class NotificationTextCache {
  static const _prefix = 'noti_text_';

  /// 캐시할 키 목록 (번역 키 → SharedPreferences 키)
  static const _keys = [
    'noti_channel_name',
    // iOS Notification Service Extension이 읽는 문구.
    // 확장은 별도 프로세스라 GetX 번역을 쓸 수 없어, 여기 캐시된 값을
    // 네이티브 SharedStore가 App Group으로 넘긴다.
    'nse_delivered_title',
    'nse_delivered_body',
    // 전달 완료 영수증의 [📍 위치 전달하기] 버튼과 그 버튼을 안내하는 본문(2026-12-11 — 플랫폼마다 버튼이
    // 보이는 방식이 달라 안내가 둘). 버튼·안내가 **둘 다 캐시돼 있을 때만** 영수증이 버튼을 단다.
    // ⚠️ 옛 키 `nse_delivered_location_hint`("터치하면 위치도 전달")를 다시 읽지 말 것 — 1.3.9+79 기기에
    // 캐시가 남아 있어, 읽으면 업데이트 뒤 앱을 아직 안 연 기기에 "탭하면 보낸다"는 거짓 문구가 뜬다.
    'nse_delivered_action',
    'nse_delivered_action_hint_android',
    'nse_delivered_action_hint_ios',
    'offline_alarm_title',
    'offline_alarm_body',
  ];

  /// 포그라운드에서 호출 — 현재 locale 기준 번역 문자열을 캐시
  static Future<void> cacheAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in _keys) {
      final translated = key.tr;
      // .tr 실패 시 (키 그대로 반환) 캐시하지 않음
      if (translated != key) {
        await prefs.setString('$_prefix$key', translated);
      }
    }
  }

  /// 백그라운드 isolate에서 호출 — 캐시된 번역 문자열 반환
  /// 캐시가 없으면 [fallback] 반환
  static Future<String> get(String key, {String fallback = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_prefix$key') ?? fallback;
  }
}
