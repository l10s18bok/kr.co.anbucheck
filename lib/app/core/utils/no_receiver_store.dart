import 'package:shared_preferences/shared_preferences.dart';

/// **지금 내 안부를 받을 사람이 없는가** — 마지막 안부 응답의 `no_receiver`(서버 `services/no_receiver.py`).
///
/// "받을 사람 없음" = 구독 중인 보호자가 한 명도 없고, 나를 위한 안부도 이용 중이 아니다(2026-12-18).
/// 안부 보내기는 그대로다 — 서버는 받아 기록하고, 앱은 **전송 성공으로 다룬다**(재예약·보류 큐 삭제·미전송 알림
/// 정리 그대로). 바뀌는 것은 보이는 알림뿐이다:
/// - Android: 전달 완료 알림도, 전송 실패(미전송) 알림도 띄우지 않는다. Kotlin v2(`AnbuMessagingService`)도
///   같은 키(`flutter.hb_no_receiver`)를 읽어 모든 결과를 숨기고, `V2HeartbeatSender`가 자기 응답으로 적는다.
/// - iOS: 전달 완료 대신 "✅ 오늘의 안부를 기록했습니다 / 지금은 안부를 받을 보호자가 없습니다"(`nse_no_receiver_*`).
///   확장은 자기 응답으로 App Group 값을 따로 적는다(`HeartbeatStore.noReceiver`).
///
/// ⚠️ 응답에 값이 없으면 false로 **덮어쓴다** — 이전 값을 남기지 않는다(옛 서버·다시 결제한 날).
class NoReceiverStore {
  static const key = 'hb_no_receiver';

  static Future<void> save(bool noReceiver) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, noReceiver);
  }

  static Future<bool> get() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // 워커·Kotlin이 다른 isolate에서 썼을 수 있다
    return prefs.getBool(key) ?? false;
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}
