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
    // 영수증 본문이 되는 위치 공유 안내(2026-12-11부터 본문은 이 문장 하나). **캐시돼 있을 때만** 영수증이 전달 완료 표시를 단다 —
    // 안내 없는 영수증을 탭해 위치가 바로 나가는 일을 막는다(업데이트 후 앱을 아직 안 연 기기).
    'nse_delivered_location_hint',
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
