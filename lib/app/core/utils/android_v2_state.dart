import 'dart:convert';
import 'dart:io' show Platform;

import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/utils/time_utils.dart';

/// FCM v2 되돌림 장치(`.ref/Android-FCM-v2-정시트리거-체크리스트.md` Phase C ①②)의 Dart 쪽 상태·판정.
///
/// WorkManager one-off·periodic을 예약시각 **+5분**으로 미룰지 정한다 — 서버가 이 기기에 정각 v2를
/// 보내는 중이고(① `android_v2_active`) v2가 실제로 오고 있을 때(② 마지막 수신이 어제 이후)만.
/// 꺼진 상태는 v2 이전 버전과 같은 동작(정각)이다.
///
/// ⚠️ **Kotlin `V2State.kt`와 같은 키·같은 규칙이다.** 백그라운드 isolate에는 MethodChannel이 없어
/// Kotlin을 부를 수 없으므로 두 곳에 있다. 한쪽을 바꾸면 다른 쪽도 고친다 — 어긋나면 알람과 one-off이
/// 서로 다른 시각에 뜬다.
class AndroidV2State {
  AndroidV2State._();

  static const activeKey = 'android_v2_active';
  static const activeSinceKey = 'android_v2_active_since';
  static const receivedDateKey = 'v2_received_date';
  static const diagKey = 'device_diag';
  static const _legacyTestKey = 'android_v2_test';

  static const shift = Duration(minutes: 5);

  /// 마지막 v2 수신일(없으면 켜진 날)이 이보다 오래되면 끈다 — 1이면 "어제 이후".
  static const _maxSilentDays = 1;

  /// WorkManager 콜백이 자기 `source`(one-off·periodic)를 심는다 — 전송 payload의 `trigger`.
  /// isolate마다 따로라 포그라운드 isolate에서는 null로 남는다(→ `foreground`).
  static String? workerSource;

  /// 위 ①② 판정.
  static bool shiftActive(SharedPreferences prefs, DateTime now) {
    if (!Platform.isAndroid) return false;
    // 새 키가 없으면 옛 시험 플래그(1.3.7+71~1.3.8+73)를 쓴다 — Kotlin `V2State.shiftActive`와 같은 이유.
    final active = prefs.containsKey(activeKey)
        ? prefs.getBool(activeKey) == true
        : prefs.getBool(_legacyTestKey) == true;
    if (!active) return false;
    final dates = [
      _date(prefs.getString(receivedDateKey)),
      _date(prefs.getString(activeSinceKey)),
    ].whereType<DateTime>().toList();
    if (dates.isEmpty) return true; // 켜진 날 기록이 아직 없다 — 서버 말을 믿는다
    final ref = dates.reduce((a, b) => a.isAfter(b) ? a : b);
    final today = DateTime(now.year, now.month, now.day);
    return !ref.isBefore(today.subtract(const Duration(days: _maxSilentDays)));
  }

  /// 서버 신호 저장 — false→true로 바뀌었거나 켜진 날 기록이 없으면 오늘을 켜진 날로 찍는다.
  /// `null`(필드 없음·조회 실패)이면 아무것도 바꾸지 않는다.
  static Future<void> storeServerSignal(dynamic value) async {
    if (!Platform.isAndroid || value is! bool) return;
    try {
      final prefs = await getReloadedPrefs();
      final prev = prefs.getBool(activeKey) == true;
      await prefs.setBool(activeKey, value);
      if (value && (!prev || prefs.getString(activeSinceKey) == null)) {
        await prefs.setString(activeSinceKey, formatYmd(DateTime.now()));
      }
    } catch (_) {}
  }

  /// heartbeat payload에 **전송 직전** 덧붙일 필드(서버 `trigger`·`v2_received`·`diag`).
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

  static DateTime? _date(String? ymd) {
    if (ymd == null) return null;
    final d = DateTime.tryParse(ymd);
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }
}
