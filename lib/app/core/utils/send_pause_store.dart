import 'package:shared_preferences/shared_preferences.dart';

/// 구독이 끝나 **안부 보내기가 멈췄는가** — 마지막 안부 응답의 `blocked`(서버 `services/send_gate.py`).
///
/// 서버는 멈춘 사람의 안부도 받아 기록한다. 그래서 앱은 이 값이 true여도 **전송 성공으로 다룬다**
/// (재예약·보류 큐 삭제·미전송 알림 정리는 그대로). 바뀌는 것은 보이는 안내뿐이다 — "✅ 안부 전달 완료"
/// 대신 "안부 보내기가 멈춰 있습니다"(`nse_paused_*`). 실패로 다루면 매일 재시도와 미전송 알림이 뜬다.
///
/// Android v2(Kotlin `V2HeartbeatSender`)도 같은 키(`flutter.hb_send_blocked`)에 쓰고 읽는다.
/// iOS 확장은 자기 응답으로 App Group 값을 따로 적는다(`HeartbeatStore.sendBlocked`).
class SendPauseStore {
  static const key = 'hb_send_blocked';

  static Future<void> save(bool blocked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, blocked);
  }

  static Future<bool> get() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // 워커·Kotlin이 다른 isolate에서 썼을 수 있다
    return prefs.getBool(key) ?? false;
  }
}
