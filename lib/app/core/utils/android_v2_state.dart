import 'dart:convert';
import 'dart:io' show Platform;

import 'package:anbucheck/app/core/utils/time_utils.dart';

/// FCM v2 구제 트리거의 Dart 쪽 **기록**(`.ref/Android-FCM-v2-정시트리거-체크리스트.md` Phase C — 측정·③ 입력).
///
/// heartbeat를 보내는 순간 `trigger`(보낸 경로)·`v2_received`(오늘 v2 콜백이 불렸나 — 서버 ③ 자동 제외의 입력)·
/// `diag`(기기 상태)를 덧붙인다. 값은 Kotlin `V2State.kt`가 같은 prefs 키에 기록한다.
///
/// ⚠️ **알람·워커를 미루는 판정은 없다**(2026-11-30 결정). 서버가 v2를 예약시각 **+10분에 "아직 안부가 없는
/// 기기"에만** 보내는 구제 수단으로 바꿔, one-off·periodic·알람은 언제나 정각이다. 그래서 예전의 서버 신호
/// (`android_v2_active`) 저장·2일 미수신 복귀도 없앴다 — v2가 멈춰도 이 앱의 동작은 바뀌지 않는다.
class AndroidV2State {
  AndroidV2State._();

  static const receivedDateKey = 'v2_received_date';
  static const diagKey = 'device_diag';

  /// WorkManager 콜백이 자기 `source`(one-off·periodic·alarm)를 심는다 — 전송 payload의 `trigger`.
  /// isolate마다 따로라 포그라운드 isolate에서는 null로 남는다(→ `foreground`).
  static String? workerSource;

  /// heartbeat payload에 **전송 직전** 덧붙일 필드(서버 `trigger`·`v2_received`·`diag`·`v2_capable`).
  /// 보류 큐에 저장되는 `toJson()`에는 넣지 않는다 — 보내는 순간의 경로·상태여야 한다(시간대와 같은 이유).
  static Future<Map<String, dynamic>> payloadExtras({
    required bool manual,
    String? scheduledKey,
  }) async {
    if (!Platform.isAndroid) return const {};
    final extras = <String, dynamic>{
      // 이 앱이 v2 콜백을 가졌다 — 서버가 `supports_push_heartbeat`를 켠다. 그 플래그는 원래 앱 포그라운드
      // (FCM 토큰 보고)에서만 켜져, 업데이트 후 앱을 열지 않는 대상자가 v2 대상에 못 들어왔다.
      // ⚠️ try 밖에 둔다 — prefs 읽기가 실패해도 이 값은 실려야 한다.
      'v2_capable': true,
      'trigger': manual
          ? 'manual'
          : (scheduledKey?.startsWith('recovery_') ?? false)
              ? 'recovery'
              : (workerSource ?? 'foreground'),
    };
    try {
      final prefs = await getReloadedPrefs();
      extras['v2_received'] =
          prefs.getString(receivedDateKey) == formatYmd(DateTime.now());
      final raw = prefs.getString(diagKey);
      if (raw != null) {
        final diag = jsonDecode(raw);
        if (diag is Map) extras['diag'] = diag;
      }
    } catch (_) {}
    return extras;
  }
}
