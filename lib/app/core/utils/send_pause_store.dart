import 'dart:io';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 구독이 끝나 **안부 보내기가 멈췄는가** — 마지막 안부 응답의 `blocked`(서버 `services/send_gate.py`).
///
/// 서버는 멈춘 사람의 안부도 받아 기록한다. 그래서 앱은 이 값이 true여도 **전송 성공으로 다룬다**
/// (보류 큐 삭제·미전송 알림 정리는 그대로). 실패로 다루면 매일 재시도와 미전송 알림이 뜬다.
/// 2026-12-18 사용자 결정 — 멈추면 **알림을 띄우지 않고 앱 자체 예약(알람·워커·iOS 미전송 예약)도 멈춘다.**
/// 서버도 멈춘 사람에게 안부 계열 푸시를 보내지 않는다. 다시 결제하면 서버가 다시 보내기 시작하고, 그 응답이나
/// 앱 열기(`/devices/me`의 `send_blocked`)로 false를 받아 예약이 되살아난다.
///
/// Android v2(Kotlin `V2HeartbeatSender`)도 같은 키(`flutter.hb_send_blocked`)에 쓰고 읽는다.
/// iOS 확장은 자기 응답으로 App Group 값을 따로 적는다(`HeartbeatStore.sendBlocked`).
class SendPauseStore {
  static const key = 'hb_send_blocked';

  static Future<void> save(bool blocked) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, blocked);
    // iOS: 확장 쪽(App Group `nse_send_blocked`)에도 적는다 — 미전송 예약(오프라인 폴백) 재무장이 그 값을 보고 멈추거나
    // 되살린다. 멈추면 남은 예약도 지운다(AppDelegate `setSendBlocked`). 앱 밖 isolate면 채널이 없어 조용히 건너뛴다.
    if (Platform.isIOS) {
      try {
        await const MethodChannel('kr.co.anbucheck/notifications')
            .invokeMethod<void>('setSendBlocked', {'blocked': blocked});
      } catch (_) {}
    }
  }

  static Future<bool> get() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload(); // 워커·Kotlin이 다른 isolate에서 썼을 수 있다
    return prefs.getBool(key) ?? false;
  }
}
