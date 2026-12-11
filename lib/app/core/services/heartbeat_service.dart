import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding;
import 'package:battery_plus/battery_plus.dart';
import 'package:pedometer_2/pedometer_2.dart' as p2;
import 'package:screen_state/screen_state.dart';
import 'package:anbucheck/app/core/services/heartbeat_worker_service.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/data/datasources/local/heartbeat_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/heartbeat_lock_datasource.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/heartbeat_remote_datasource.dart';
import 'package:anbucheck/app/data/models/heartbeat_request.dart';
import 'package:anbucheck/app/core/utils/device_timezone.dart';

/// Heartbeat 수집 → suspicious 판정 → 서버 전송 (오프라인 시 큐 저장)
///
/// suspicious 판정 우선순위 (manual 제외 자동 경로):
///   1) steps_delta > 0             → false (걸음 = 활동 증거)
///   2) isInteractiveAtTrigger=true → false (worker fire 시점 화면 깨어있음 =
///                                    사용자가 폰을 깨워 Doze 해제 → 사용 흔적)
///   3) 그 외                       → true  (걸음 없음 + Doze maintenance/
///                                    상태 미상 → 활동 증거 없음)
///   - manual=true → 무조건 false (버튼 탭 자체가 활동 증거)
///
/// [isInteractiveAtTrigger]는 worker 콜백에서 ScreenState.isInteractive()로
/// 조회한 값을 전달한다. 포그라운드 경로(앱 열기 자동 전송·수동 보고)에서는
/// 앱이 포그라운드에 있다는 것 자체가 interactive 상태의 증거이므로 true를
/// 명시 전달한다. null이 들어오는 경로는 기본적으로 존재하지 않아야 하며,
/// 만약 null이 전달되면 걸음수 단독 판정으로 fallback된다.
/// 보류 큐 payload가 **오늘 것인가** — `_sendPendingInternal`의 마커 갱신 기준.
///
/// ⚠️ **키 문자열 전체가 아니라 날짜만 비교한다.** `scheduled_key`에는 예약시각이 함께
/// 들어 있는데(`<날짜>_HH:mm`), 예약시각은 사용자 변경뿐 아니라 `_syncScheduleFromServer`
/// (포그라운드 진입마다 실행)로도 바뀐다. 전체 문자열을 비교하면 18:00에 큐에 담긴 **오늘**
/// payload가 예약시각이 20:00로 바뀐 뒤 "지난 기록"으로 오분류되고, 뒤이은 정시 전송과 함께
/// 서버에 **오늘 날짜 기록 2건**이 도착해 "오늘 안부 확인 완료" Push가 중복된다.
/// 서버 판정(`anbucheck-server/services/heartbeat_keys.py`의 `intended_date`)도 날짜만
/// 보므로 양쪽 기준을 반드시 일치시켜야 한다.
///
/// 날짜 출처 우선순위:
///   1. `scheduled_key`의 앞 10자 — 자동 전송
///   2. `timestamp`의 기기 로컬 날짜 — 수동 보고(키가 null)
///   3. 둘 다 해석 불가 → **오늘로 간주**(기존 동작 유지). 여기서 "지난 것"으로 판단하면
///      같은 날 heartbeat가 두 번 나갈 수 있어 보수적으로 처리한다.
///
/// 회복 전송(`recovery_<날짜>`)은 애초에 보류 큐를 쓰지 않지만, 들어오더라도 정시 슬롯을
/// 소비해서는 안 되므로 명시적으로 제외한다.
bool heartbeatPayloadIsFromToday(Map<String, dynamic> payload, DateTime now) {
  final key = payload['scheduled_key'] as String?;
  if (key != null && key.startsWith('recovery_')) return false;

  if (key != null && key.length >= 10) {
    final datePart = key.substring(0, 10);
    if (DateTime.tryParse(datePart) != null) {
      return datePart == formatYmd(now);
    }
  }

  final ts = payload['timestamp'] as String?;
  if (ts != null) {
    final parsed = DateTime.tryParse(ts);
    if (parsed != null) return formatYmd(parsed.toLocal()) == formatYmd(now);
  }
  return true;
}

class HeartbeatService {
  /// 동일 isolate 내 중복 실행 방지 (execute + sendPending 공유)
  static bool _busy = false;

  /// 전송 1회 실행의 전체 예산.
  ///
  /// Doze 유지보수 창은 `min_deep_maintenance_time=30s`이고 이 앱 테스트 기기 실측은
  /// 약 64초였다. 창이 만료되면 워커가 `onStopJob`으로 즉시 종료되므로, 전송이 창을
  /// 넘기면 **그 뒤의 재예약·마커 저장이 통째로 유실**된다. 재시도 횟수나 개별 타임아웃을
  /// 조율하는 대신 전체 상한 하나로 창 예산과 직접 대응시킨다.
  static const _sendDeadline = Duration(seconds: 20);

  /// Google Fit Local Recording API 구독 선점 (Android 전용).
  ///
  /// Android 재설치 후 getStepCount가 최초 호출되는 시점에 구독이 생성된다.
  /// heartbeat 전송 조건(isScheduleInFuture)에 막혀 당일 heartbeat가 나가지
  /// 않으면 구독이 생성되지 않아 다음날 steps_delta = 0이 전송된다.
  /// onInit에서 이 메서드를 호출해 구독을 미리 확보한다.
  ///
  /// getStepCount는 로컬 쿼리라 오버헤드가 거의 없으며 매 onInit 호출이 허용된다.
  static Future<void> warmUpStepSubscription() async {
    if (!Platform.isAndroid) return;
    try {
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      await p2.Pedometer()
          .getStepCount(from: midnight, to: now)
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  final _heartbeatDs  = HeartbeatLocalDatasource();
  final _lockDs       = HeartbeatLockDatasource();
  final _tokenDs      = TokenLocalDatasource();
  final _battery      = Battery();

  /// [execute] 진입부터의 경과 — `HeartbeatSend: BEGIN`의 `t=` 진단 전용.
  final _execWatch    = Stopwatch();

  /// 전송 없이 끝나는 종료 경로를 릴리스 로그로 남긴다 (`HeartbeatSend: SKIP …`).
  ///
  /// 이 경로들은 `debugPrint`만 있었고 릴리스에서는 그것이 꺼져 있어, 워커가 떠도
  /// **전송 바이트 0 · `send_failed` 알림 없음**으로 끝나 원인을 가를 수 없었다
  /// (2026-10-14 실측: 19:36 알람 창 91초·20:30 FCM 창·화면 켜짐 구간 모두에서 앱 트래픽 0).
  /// OK/FAIL과 같은 태그를 써서 `grep HeartbeatSend` 한 번으로 한 사이클의 결말이 다 보이게 한다.
  /// 판정에는 쓰지 않는다.
  static Future<void> _logSkip(String reason, {String? key}) => ScreenState.log(
        'HeartbeatSend',
        'SKIP src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
            'reason=$reason key=${key ?? "-"}',
      );

  /// 이 isolate의 직전 [execute]가 **다른 경로가 보내는 중이라** 빠졌는가(`busy`·락 획득 실패).
  /// 화면 표시 전용 — [waitForInFlightSend]를 부를지 정하는 데만 쓴다. 판정·전송에는 쓰지 않는다.
  static bool _lastSkippedForInFlight = false;
  static bool get lastSkippedForInFlight => _lastSkippedForInFlight;

  /// [execute]가 다른 경로(Kotlin v2·워커·다른 isolate)의 진행 중 전송 때문에 빠졌을 때, 그 전송이 끝나
  /// 오늘 마커가 찍히는지 잠깐 지켜본다. 반환: 기다리는 동안 오늘 전송이 확인됐는가.
  ///
  /// 왜: 포그라운드 자동 전송이 `lock-held`로 빠진 직후 화면이 상태를 다시 읽으면 앞 경로는 아직 전송
  /// 중이라 마커가 비어 있다 — 카드가 "미전송"으로 보이고, 알림 탭으로 들어왔으면 빨강 흔들림까지 나간다
  /// (1초 뒤 실제로는 전달됨). 2026-12-09 v2가 같은 락에 참여하면서 v2 도착 순간 앱을 연 경우에도 생긴다.
  /// 최대 [timeout] — Kotlin v2 처리 예산(약 20초)과 Dart 전송 데드라인(20초)에 맞춘다. 앞 경로가 실패하면
  /// 끝까지 기다린 뒤 `false`(그때 보이는 "미전송"은 사실이다). 표시 전용이며 전송하지 않는다.
  static Future<bool> waitForInFlightSend({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final today = formatYmd(DateTime.now());
    final tokenDs = TokenLocalDatasource();
    final watch = Stopwatch()..start();
    while (watch.elapsed < timeout) {
      await getReloadedPrefs();
      if (await tokenDs.getLastHeartbeatDate() == today) {
        await ScreenState.log('HeartbeatSend',
            'WAIT in-flight → sent ms=${watch.elapsedMilliseconds}');
        return true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await ScreenState.log('HeartbeatSend',
        'WAIT in-flight → timeout ms=${watch.elapsedMilliseconds}');
    return false;
  }

  /// heartbeat 1회 실행
  /// [manual] 대상자가 직접 버튼을 눌러 전송한 경우 true
  /// [recovery] 예약시각 이전 "회복 전송"인 경우 true — 전날 미전송 갭이 있을 때
  ///   사용자가 폰을 켠 시점에 보내는 추가 신호. 그 날 정시 슬롯을 소비하지 않으며
  ///   (별도 키 `recovery_<날짜>` + 마커 lastRecoveryDate 사용), 걸음수는 싣지 않는다.
  /// [isInteractiveAtTrigger] worker fire 시점의 PowerManager.isInteractive() 값.
  ///   Android worker 콜백에서만 실제 값을 전달하며, 포그라운드 호출부는 true를 명시 전달.
  ///
  /// **반환값 = "서버에 실제로 도달했는가".** 아래 경우 모두 `false`다:
  ///   - `_busy`로 스킵 (다른 전송이 진행 중)
  ///   - device_id/token 없음
  ///   - 당일 이미 전송됨(`lastScheduledKey` 일치) 또는 SQLite 락 획득 실패
  ///   - 전송 시도했으나 실패 (보류 큐 저장)
  ///
  /// ⚠️ 이 반환값이 필요한 이유: 과거에는 `void`라 호출자가 스킵/실패를 구분할 수 없었고,
  /// 그 탓에 [SafetyHomeBaseController.reportNow]가 **아무것도 보내지 않고도**
  /// "보호자에게 안부를 전했습니다" 스낵바를 띄우고 하루 1회 수동 보고 제한까지
  /// 소모했다. 새 호출부를 추가할 때 반환값을 무시하려면 그 경로가 사용자에게
  /// 성공을 주장하지 않는지 반드시 확인할 것.
  Future<bool> execute({
    bool manual = false,
    bool recovery = false,
    bool? isInteractiveAtTrigger,
  }) async {
    _lastSkippedForInFlight = false;
    if (_busy) {
      _lastSkippedForInFlight = true;
      await _logSkip('busy');
      return false;
    }
    _busy = true;
    _execWatch.start();
    try {
      final deviceId    = await _tokenDs.getDeviceId();
      final deviceToken = await _tokenDs.getDeviceToken();
      if (deviceId == null || deviceToken == null) {
        await _logSkip('no-credentials');
        return false;
      }

      if (recovery) {
        // ★ 회복 전송 **전에 지난 날짜 보류 메모를 먼저 비운다.**
        //
        // 회복 전송은 "살아있음"만 알리고 걸음수를 싣지 않는다. 그래서 과거에는 n일
        // 오프라인으로 큐에 남은 n일 걸음수가, n+1일 아침 회복 전송이 성공한 뒤에도
        // **그날 정시 전송(오후)까지 큐에서 대기**했다(2026-08-20 실측: 09:19 회복
        // 성공 → 8/19분 81보는 15:35 정시 전송에야 도착. 6시간 지연).
        // 회복 전송이 성공했다는 것은 이미 망이 열렸다는 뜻이므로, 같은 창에서
        // 지난 기록을 함께 부치는 것이 자연스럽다.
        //
        // ⚠️ **오늘 날짜 메모는 여기서 보내지 않는다.** `_sendPendingInternal`이
        // 오늘 payload에는 `lastScheduledKey` 마커를 찍어 정시 슬롯을 소비하므로,
        // 예약시각 정시 전송이 통째로 스킵되어 그날 걸음수가 0이 된다. 오늘 메모는
        // 정시 경로(`execute()`의 아래 분기)가 처리한다.
        final stale = await _heartbeatDs.getPending();
        if (stale != null &&
            !heartbeatPayloadIsFromToday(stale, DateTime.now())) {
          await _sendPendingInternal(deviceToken);
        }
        return await _executeRecovery(deviceId, deviceToken);
      }

      // 보류 큐가 있으면 먼저 전송
      final pending = await _heartbeatDs.getPending();
      if (pending != null) {
        await _sendPendingInternal(deviceToken);
      }

      return await _executeInternal(
        deviceId: deviceId,
        deviceToken: deviceToken,
        manual: manual,
        isInteractiveAtTrigger: isInteractiveAtTrigger,
      );
    } finally {
      _busy = false;
    }
  }

  /// 반환값 = 서버 도달 여부 ([execute] 문서 참조).
  Future<bool> _executeInternal({
    required String deviceId,
    required String deviceToken,
    bool manual = false,
    bool? isInteractiveAtTrigger,
  }) async {
    // 동일 예약시각에 대한 중복 전송 방어 (날짜+예약시각 조합)
    // manual=true는 무조건 전송 (suspicious 알림 응답, 수동 보고)
    //
    // 책임 분리 구조:
    //   - lastScheduledKey: 성공 마커. API 전송 성공 + lastHeartbeatDate 저장 후에만 save.
    //     당일 재전송 차단 전용 (SharedPreferences).
    //   - HeartbeatLockDatasource: cross-isolate mutual exclusion 락 (SQLite UNIQUE).
    //     WorkManager는 워커마다 새 isolate를 생성하므로 SharedPreferences 기반
    //     reload→check→save 패턴은 CAS가 아니어서 두 isolate가 같은 ms에 진입하면
    //     둘 다 통과하는 race window가 존재했다. SQLite UNIQUE INSERT는 cross-isolate
    //     원자 연산이라 하나만 성공하고 나머지는 UniqueConstraintError로 즉시 실패한다.
    await getReloadedPrefs();
    final now = DateTime.now();
    final (schedHour, schedMinute) = await _tokenDs.getHeartbeatSchedule();
    final scheduledKey = '${formatYmd(now)}_${formatHm(schedHour, schedMinute)}';

    bool lockAcquired = false;
    if (!manual) {
      final lastKey = await _tokenDs.getLastScheduledKey();
      if (lastKey == scheduledKey) {
        debugPrint('[HeartbeatService] 이미 전송 완료 — 스킵 ($scheduledKey)');
        await _logSkip('already-sent', key: scheduledKey);
        return false;
      }

      // SQLite UNIQUE INSERT로 락 획득. 다른 isolate가 이미 잡고 있으면 false 반환.
      // TTL 30초 초과한 stale 락은 tryAcquire 내부에서 일괄 삭제되므로 crashed
      // isolate가 남긴 락도 새 진입자가 이어받을 수 있다.
      lockAcquired = await _lockDs.tryAcquire(scheduledKey);
      if (!lockAcquired) {
        _lastSkippedForInFlight = true;
        await _logSkip(_lockDs.lastSkipReason ?? 'lock', key: scheduledKey);
        return false;
      }

      // 락을 잡은 **뒤** 마커 재확인 — 위의 확인과 락 획득 사이에 다른 경로(Dart isolate 또는 Kotlin v2
      // `V2HeartbeatSender` — 같은 락에 참여한다)가 전송을 끝내고 마커를 찍은 뒤 락을 놓았을 수 있다.
      // 이 확인이 없으면 방금 끝난 전송을 같은 키로 또 보낸다. 마커는 다른 isolate·Kotlin이 썼으므로 reload 필수.
      await getReloadedPrefs();
      if (await _tokenDs.getLastScheduledKey() == scheduledKey) {
        await _lockDs.release(scheduledKey);
        await _logSkip('already-sent-after-lock', key: scheduledKey);
        return false;
      }
    }

    try {
      final timestamp    = now.toUtc().toIso8601String();
      final batteryLevel = await _getBatteryLevel();
      final stepsWatch   = Stopwatch()..start();
      final stepsDelta   = await _getStepsDelta();
      stepsWatch.stop();

      // ★ 전송 직전 한 줄 — 워커가 **어디서 멈췄는지** 가르는 경계다.
      // SKIP/OK/FAIL은 함수가 끝까지 실행돼 빠져나갈 때만 찍히므로, 실행 도중 멈추거나
      // 죽으면 아무것도 남지 않는다(2026-10-14: job 6분 실행·앱 트래픽 0·실패 알림 없음).
      //   `→ execute` 뒤에 BEGIN 없음      → 보류 큐·락·배터리·걸음수 단계에서 멈춤
      //   BEGIN 있고 OK/FAIL 없음          → 네트워크 시도 중 멈춤
      // `t=`는 execute 진입부터의 경과, `stepsMs=`는 걸음수 조회 시간(33초 사례 기준선).
      if (!manual) {
        await ScreenState.log(
          'HeartbeatSend',
          'BEGIN src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
              'key=$scheduledKey t=${_execWatch.elapsedMilliseconds}ms '
              'stepsMs=${stepsWatch.elapsedMilliseconds} steps=${stepsDelta ?? "-"}',
        );
      }

      // suspicious 판정 (manual 제외 자동 경로):
      //   1) steps > 0                     → false (걸음 = 활동 증거)
      //   2) isInteractiveAtTrigger=true   → false (화면 깨어있는 상태에서 fire
      //                                      = 사용자가 폰을 깨워 Doze 해제)
      //   3) 그 외                         → true  (걸음 없음 + Doze maintenance/
      //                                      미상)
      bool suspicious;
      if (manual) {
        suspicious = false;
      } else if (stepsDelta != null && stepsDelta > 0) {
        suspicious = false;
      } else if (isInteractiveAtTrigger == true) {
        suspicious = false;
      } else {
        suspicious = true;
      }

      debugPrint(
        '[HeartbeatService] suspicious 판정: steps=$stepsDelta '
        'isInteractive=${isInteractiveAtTrigger ?? 'null'} manual=$manual → suspicious=$suspicious',
      );

      final request = HeartbeatRequest(
        deviceId:     deviceId,
        timestamp:    timestamp,
        manual:       manual,
        stepsDelta:   stepsDelta,
        suspicious:   suspicious,
        batteryLevel: batteryLevel,
        // 자동 heartbeat만 key 전송 — 수동 보고는 서버 dedup 우회.
        scheduledKey: manual ? null : scheduledKey,
      );

      return await _sendOrSavePending(
          request, deviceToken, schedHour, schedMinute);
    } finally {
      if (lockAcquired) {
        await _lockDs.release(scheduledKey);
      }
    }
  }

  /// 회복 전송 — 예약시각 이전 "살아있음" 신호 (전날 미전송 갭 + 폰 켜짐).
  ///
  /// 정시 전송과의 결정적 차이:
  ///   - 그 날 정시 슬롯을 소비하지 않는다 — lastHeartbeatDate / lastScheduledKey를
  ///     건드리지 않고 재예약(_onHeartbeatSent)도 하지 않으므로, 예약시각 정시
  ///     전송이 그대로 수행되어 종일 걸음수를 정확히 기록한다.
  ///   - 걸음수를 싣지 않는다(steps_delta=null) — 예약시각 전 부분 집계가
  ///     보호자에게 어중간한 "오늘 N보" 알림으로 나가는 것을 막는다.
  ///   - 전용 키 `recovery_<날짜>`를 쓴다 — 정시 키(`<날짜>_HH:mm`)와 달라 정시
  ///     전송을 서버 idempotency가 막지 않으며, 회복 전송 자체의 동시 발화 race는
  ///     이 키 기반 SQLite 락 + 서버 (device_id, scheduled_key) dedup으로 차단한다.
  ///   - 실패 시 pending 큐에 넣지 않는다 — pending 경로가 lastScheduledKey를 저장해
  ///     슬롯을 소비하기 때문. 다음 periodic fire 또는 정시 전송이 자연 회복한다.
  ///   - 당일 1회 제한 마커는 lastRecoveryDate(별도) — 오전 periodic 반복 발사 차단.
  Future<bool> _executeRecovery(String deviceId, String deviceToken) async {
    await getReloadedPrefs();
    final now = DateTime.now();
    final today = formatYmd(now);

    // 당일 회복 전송 이미 완료 → 스킵
    final recoveryKey = 'recovery_$today';
    if (await _tokenDs.getLastRecoveryDate() == today) {
      debugPrint('[HeartbeatService] 회복 전송 이미 완료 — 스킵 ($today)');
      await _logSkip('recovery-done', key: recoveryKey);
      return false;
    }

    // cross-isolate 원자 락 (회복 전용 키). 동시 발화한 두 isolate 중 하나만 통과.
    if (!await _lockDs.tryAcquire(recoveryKey)) {
      await _logSkip(_lockDs.lastSkipReason ?? 'lock', key: recoveryKey);
      return false;
    }

    try {
      final batteryLevel = await _getBatteryLevel();
      final request = HeartbeatRequest(
        deviceId:     deviceId,
        timestamp:    now.toUtc().toIso8601String(),
        manual:       false,
        stepsDelta:   null, // 회복 전송은 걸음수 미포함 — 종일 집계는 정시 전송이 담당
        suspicious:   false, // 기기 온라인 = 대상자 근처에 기기 있음 = 활동 증거
        batteryLevel: batteryLevel,
        scheduledKey: recoveryKey, // 정시 키와 분리 — 정시 전송을 서버 dedup이 막지 않음
      );

      final remote = HeartbeatRemoteDatasource(deviceToken);
      // 정시 전송과 동일한 창 예산을 적용한다. 망 제약(NetworkType.connected)을 제거한 뒤로
      // 이 경로는 **오프라인에서도 발화**하므로, 상한이 없으면 백오프·타임아웃으로 Doze 창을
      // 넘겨 워커가 죽는다(그 뒤 재무장·마커가 유실).
      final deadline = DateTime.now().add(_sendDeadline);
      for (var attempt = 1; attempt <= 3; attempt++) {
        try {
          await remote.send(request);
          debugPrint('[HeartbeatService] 회복 전송 성공 (시도 $attempt)');
          await _tokenDs.saveLastRecoveryDate(today);
          // 통신 복구 입증 — 잔존 "망 끊김" 알림 및 서버 safety_net 알림 제거.
          // _onHeartbeatSent는 호출하지 않음(정시 슬롯 미소비 불변식 유지).
          await LocalAlarmService.cancelSendFailed();
          await LocalAlarmService.cancelSubjectSafetyNet();
          return true;
        } catch (e) {
          debugPrint('[HeartbeatService] 회복 전송 실패 (시도 $attempt): $e');
          final unreachable = e is HeartbeatSendException && e.isUnreachable;
          // pending 큐 미사용 — 다음 fire/정시 전송이 회복한다.
          if (attempt == 3 || !DateTime.now().isBefore(deadline)) {
            // 회복 전송은 실패 알림을 띄우지 않아 이 줄이 유일한 흔적이다.
            await ScreenState.log(
              'HeartbeatSend',
              'FAIL src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
                  'recovery=true attempt=$attempt unreachable=$unreachable '
                  'key=$recoveryKey',
            );
            return false;
          }
          // 연결 자체가 안 되면 백오프가 무의미하다 — 창 예산만 태운다.
          if (!unreachable) {
            await Future.delayed(Duration(seconds: attempt * 5));
          }
        }
      }
      return false;
    } finally {
      await _lockDs.release(recoveryKey);
    }
  }

  /// 보류 중인 heartbeat 재전송 (네트워크 복구 시 호출)
  Future<void> sendPending(String deviceToken) async {
    if (_busy) return;
    _busy = true;
    try {
      await _sendPendingInternal(deviceToken);
    } finally {
      _busy = false;
    }
  }

  Future<void> _sendPendingInternal(String deviceToken) async {
    final payload = await _heartbeatDs.getPending();
    if (payload == null) return;
    final (schedHour, schedMinute) = await _tokenDs.getHeartbeatSchedule();
    try {
      await HeartbeatRemoteDatasource(deviceToken).send(_fromJson(payload));
      // **내가 읽어서 보낸 그 payload일 때만** 삭제한다. 이 함수는 SQLite 락을 잡지 않으므로,
      // 전송하는 사이 다른 isolate가 오늘 메모를 새로 저장했을 수 있다. 무조건 지우면
      // 그 오늘 메모가 사라지고, 그쪽 전송까지 실패하면 그날 걸음수가 통째로 유실된다.
      await _heartbeatDs.clearPendingIfMatches(payload);

      final now = DateTime.now();
      final isTodaysReport = heartbeatPayloadIsFromToday(payload, now);

      // ★ 계측 — 보류 큐 재전송은 `_sendOrSavePending`을 거치지 않아 여기서 직접 남긴다.
      // 이 줄이 없던 탓에 **성공 전송에 `src=`가 통째로 비어**, 필드노트의 4줄 판독
      // (`FIRED` → `HOLD started` → `src=*` → `HOLD ended reason=heartbeat-done`)에서
      // 한 칸이 빈 채로 남았다. `heartbeat-done`은 "마커가 오늘이 됐다"만 말하므로
      // **"창 안에서 보냈다"와 "창이 열리기 직전에 이미 보내져 있었다"를 가르지 못한다** —
      // 2026-08-28(샤오미)·2026-08-30(삼성) 두 번 다 DNS 타임스탬프를 뒤져 메웠다.
      await ScreenState.log(
        'HeartbeatSend',
        'OK src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
            'pending=true today=$isTodaysReport '
            'key=${payload['scheduled_key'] ?? "-"} '
            'steps=${payload['steps_delta'] ?? "-"} '
            'tz=${DeviceTimezone.current ?? "-"}',
      );

      // 보류 큐의 payload가 **오늘 것인지 지난 날 것인지**로 갈린다.
      //
      //  · 오늘 것 (18:00 전송 실패 → 18:15 periodic이 큐를 비움)
      //    → 이게 곧 오늘의 정시 전송이므로 마커를 찍어 당일 재전송을 막는다.
      //
      //  · 지난 날 것 (n일 실패 → n+1일에 뒤늦게 전송)
      //    → **마커를 찍지 않는다.** 어제 기록을 보냈다고 오늘 것까지 보낸 걸로
      //      처리하면, 뒤이어 실행되는 _executeInternal이 lastScheduledKey 일치로
      //      스킵되어 그날 걸음수가 통째로 누락된다(막대 0). 마커를 비워두면
      //      _executeInternal이 정상 진행해 오늘 heartbeat를 따로 보낸다.
      //      서버는 payload의 scheduled_key 날짜로 두 기록을 각자의 날짜에 귀속시키고,
      //      지난 기록에는 "오늘 안부 확인 완료"/"오늘 N보" 알림을 보내지 않는다.
      //      재예약(_onHeartbeatSent)도 여기서 하지 않는다 — 뒤따르는 오늘 전송의
      //      성공 경로가 담당한다.
      if (isTodaysReport) {
        await _tokenDs.saveLastHeartbeatDate(formatYmd(now));
        await _tokenDs.saveLastHeartbeatTime(formatHm(now.hour, now.minute));
        await _tokenDs.saveLastScheduledKey(
          '${formatYmd(now)}_${formatHm(schedHour, schedMinute)}',
        );
        await _onHeartbeatSent(schedHour, schedMinute,
            receipt: payload['manual'] != true);
      } else {
        debugPrint(
          '[HeartbeatService] 지난 기록 전송 완료 '
          '(key=${payload['scheduled_key']}, ts=${payload['timestamp']}) — '
          '오늘 마커 미갱신, 정시 전송은 그대로 수행',
        );
        // 통신 복구가 입증됐으므로 잔존 안내 알림만 정리한다.
        await LocalAlarmService.cancelSendFailed();
        await LocalAlarmService.cancelSubjectSafetyNet();
      }
    } catch (e) {
      // 보류 큐 재전송은 `_sendOrSavePending`을 거치지 않아 실패도 여기서 직접 남긴다.
      await ScreenState.log(
        'HeartbeatSend',
        'FAIL src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
            'pending=true unreachable=${e is HeartbeatSendException && e.isUnreachable} '
            'key=${payload['scheduled_key'] ?? "-"}',
      );
      // pending 전송 자체는 실패 — 큐는 그대로 남겨 다음 fire에서 재시도.
      // 단 schedule은 반드시 재등록 — oneOff fire-and-not-rescheduled 차단.
      // 실패 경로이므로 periodic은 살려둔다(success: false).
      try {
        await _rescheduleNextDay(schedHour, schedMinute, success: false);
      } catch (_) {}
    }
  }

  // ── private ──────────────────────────────────────────────

  /// 반환값 = 서버 도달 여부 ([execute] 문서 참조).
  Future<bool> _sendOrSavePending(
    HeartbeatRequest request,
    String deviceToken,
    int schedHour,
    int schedMinute,
  ) async {
    // connectivity_plus 사전 체크는 두지 않는다 — Doze 상태에서 "오프라인"으로 오판하는
    // 케이스가 확인되어 제거됐다(커밋 56f38e8). 실제 도달 가능 여부는 전송 시도로 판정한다.
    //
    // ★ **전송 "전에" 메모를 남긴다.** Doze 유지보수 창은 30초~1분이고(실측 약 64초),
    //   창이 만료되면 워커는 `onStopJob` → `stopEngine()`으로 **즉시** 죽는다. 과거처럼
    //   전송이 끝난 뒤에 저장하면, 그 죽음에 걸린 날은 걸음수가 통째로 사라진다.
    //   먼저 저장해 두면 어느 시점에 죽어도 그날 기록이 남고, 다음 전송에서 복구된다.
    //   성공 시에는 `clearPendingIfMatches`로 **내가 저장한 것일 때만** 지운다.
    //   저장 성공 후 죽어 중복 전송이 되더라도 서버가 `(device_id, scheduled_key)`로
    //   dedup하므로(heartbeat_service.py) 이력·Push 모두 중복되지 않는다.
    final payload = request.toJson();
    await _heartbeatDs.savePending(payload);

    final remote = HeartbeatRemoteDatasource(deviceToken);
    // manual=true 요청은 reqKey가 null이라 race 재검사를 건너뛴다 (수동 보고는 무조건 전송).
    final reqKey = request.scheduledKey;
    // 전송 전체 예산 — Doze 창(30~60초) 안에 들어가도록 상한을 둔다. 시도 횟수·타임아웃을
    // 개별로 조율하는 것보다 창 예산과 직접 대응돼 예측 가능하다.
    final deadline = DateTime.now().add(_sendDeadline);
    for (var attempt = 1; attempt <= 3; attempt++) {
      // retry 진행 중 다른 isolate가 같은 scheduledKey로 성공했으면 즉시 중단.
      // 락 TTL(30초) < retry 최대 시간(75~105초, attempt 3 timeout 30초 포함)이라
      // retry 도중 락이 자연 만료되어 다른 진입자(다른 worker / 포그라운드 진입)가
      // 새 락으로 성공할 수 있다. 본 worker가 retry를 끝까지 진행해 attempt 3 실패
      // 분기에서 misleading "전송 실패" 알림을 띄우는 race를 차단한다.
      if (reqKey != null) {
        await getReloadedPrefs();
        if (await _tokenDs.getLastScheduledKey() == reqKey) {
          // 다른 isolate가 같은 슬롯을 이미 성공시켰다 — 내 메모는 불필요.
          await _heartbeatDs.clearPendingIfMatches(payload);
          return false;
        }
      }
      try {
        await remote.send(request);
        debugPrint('[HeartbeatService] API 전송 성공 (시도 $attempt)');
        // 성공도 남긴다 — 실패만 찍으면 "그럼 어느 계층이 보냈나"를 여전히 프로세스
        // 시작 사유로 역추적해야 한다(2026-08-26에 실제로 그랬다).
        await ScreenState.log(
          'HeartbeatSend',
          'OK src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
              'attempt=$attempt manual=${request.manual} '
              'key=${reqKey ?? "-"} steps=${request.stepsDelta ?? "-"} '
              'tz=${DeviceTimezone.current ?? "-"}',
        );
        break;
      } catch (e) {
        debugPrint('[HeartbeatService] API 전송 실패 (시도 $attempt): $e');
        // 연결 자체가 안 되면 백오프가 무의미하다(수 ms 내 즉시 실패). 창 예산만 태운다.
        final unreachable =
            e is HeartbeatSendException && e.isUnreachable;
        final outOfBudget = !DateTime.now().isBefore(deadline);
        if (attempt == 3 || outOfBudget) {
          // 실패 확정 직전 마지막 재검사 — 타임아웃 대기 중 다른 isolate가 성공했을 수
          // 있다. 이미 성공이면 알림·재예약을 모두 스킵해 misleading 안내를 막는다.
          if (reqKey != null) {
            await getReloadedPrefs();
            if (await _tokenDs.getLastScheduledKey() == reqKey) {
              await _heartbeatDs.clearPendingIfMatches(payload);
              return false;
            }
          }
          // 메모는 전송 **전에** 이미 저장돼 있으므로 여기서 다시 저장하지 않는다.
          //
          // ★ 진단 로그 — **이 알림이 어느 계층에서 났는지 그 자리에서 남긴다.**
          // 2026-08-25에 `send_failed` 알림 하나를 놓고 "알람이 실패했다"고 오진했다가,
          // 프로세스 시작 사유(`Start proc ... for service {SystemJobService}`)를 뒤져서야
          // 워커였음을 알아냈다. 그런 사후 추론이 다시 필요 없게 한다.
          // `debugPrint`는 릴리스에서 무력화되므로 **네이티브 Log.d**로 내보낸다.
          await ScreenState.log(
            'HeartbeatSend',
            'FAIL src=${HeartbeatWorkerService.triggerSource ?? "foreground"} '
                'attempt=$attempt unreachable=$unreachable '
                'outOfBudget=$outOfBudget manual=${request.manual} '
                'key=${reqKey ?? "-"} steps=${request.stepsDelta ?? "-"} '
                'tz=${DeviceTimezone.current ?? "-"} '
                'notify=${!request.manual && !_appVisible}',
          );
          // ⚠️ 앱이 화면에 떠 있을 때(포그라운드 자동 전송 실패)는 알림을 띄우지 않는다 — 2026-12-01
          // 사용자 결정. 이 알림은 "눌러서 다시 보내 주세요"인데, 알림을 탭해 들어온 사람에게 또
          // 탭하라는 모순이 됐다. 그때는 안부 홈 카드의 빨강 흔들림·"보고 대기 중"이 실패를 알린다.
          // 실패한 채 앱을 나가면 이후 periodic 워커의 실패(화면 없음 → [_appVisible] false)가 알림을 띄운다.
          if (!request.manual && !_appVisible) {
            await LocalAlarmService.notifySendFailed();
          }
          // oneOff fire-and-not-rescheduled 차단 — pending 큐가 다음 fire에서 회복할 수
          // 있도록 one-off을 내일자로 재무장한다. 단 **실패 경로이므로 periodic은 살려둬
          // (success: false)** 같은 날 네트워크 복구를 15분 폴링이 잡게 한다(Defect 1).
          // notifySendFailed 알림은 유지(다음 성공 시 _onHeartbeatSent의 cancelSendFailed가
          // 정리). 재발화는 onlyAlertOnce로 조용히 갱신돼 15분마다 재알람되지 않는다.
          await _rescheduleNextDay(schedHour, schedMinute, success: false);
          return false;
        }
        if (!unreachable) {
          await Future.delayed(Duration(seconds: attempt * 5));
        }
      }
    }

    // 전송 성공 — 이후 작업 실패가 pending 큐를 오염시키지 않도록 분리.
    // **내가 저장한 메모일 때만** 지운다(남의 메모 삭제 방지 — clearPendingIfMatches 참조).
    await _heartbeatDs.clearPendingIfMatches(payload);

    final now = DateTime.now();
    final today = formatYmd(now);
    await _tokenDs.saveLastHeartbeatDate(today);
    await _tokenDs.saveLastHeartbeatTime(formatHm(now.hour, now.minute));

    // 날짜+예약시각 키 저장 (중복 전송 방지)
    final scheduledKey = '${today}_${formatHm(schedHour, schedMinute)}';
    await _tokenDs.saveLastScheduledKey(scheduledKey);

    await _onHeartbeatSent(schedHour, schedMinute, receipt: !request.manual);
    return true;
  }

  /// 다음 정시 재예약 — **모든 종료 경로 공통** (전송 성공 / retry 3회 실패 / pending 실패).
  ///
  /// oneOff은 fire-and-forget이라 매 fire마다 재등록이 없으면 다음 날 트리거가 사라진다.
  /// 전송 실패 분기까지 포함해 호출함으로써 oneOff 영구 누락을 차단한다.
  ///   - iOS 로컬 안전망 알림 → 내일로 재예약 (성공/실패 무관, 결정적)
  ///   - Android WorkManager → [success]에 따라 분기:
  ///       · success=true  → `schedule()` — one-off + periodic 모두 내일자로 재등록.
  ///         오늘 일이 끝났으므로 periodic도 내일로 재워 밤샘 15분 폴링을 꺼 배터리 절약.
  ///       · success=false → `rescheduleOneOffOnly()` — one-off만 내일자로 재무장하고
  ///         **periodic 15분 폴링은 살려둔다**. 오늘 아직 전송에 실패한 상태이므로 살아있는
  ///         periodic이 같은 날 네트워크 복구를 15분 내 잡아 보류 큐를 비워야 한다.
  ///         과거에는 실패 분기도 풀 schedule()을 불러 periodic을 내일로 밀어, 일시적 통신
  ///         장애가 그날의 15분 안전망을 통째로 해체하던 결함(Defect 1)이 있었다.
  ///
  /// **Race 가드**: 사용자가 G+S 비활성화/탈퇴 직후 워커 isolate에서 마지막 heartbeat가
  /// 종료되며 이 함수가 호출되는 경우, 비활성화 의도와 정반대로 schedule을 재등록하는
  /// race가 가능했다(disableSubjectFeature/deleteAccount의 cancel과 인터리브). SharedPreferences를
  /// reload해 최신 role/isAlsoSubject를 다시 확인하고, heartbeat 책임이 해제된 상태면
  /// 조용히 스킵한다. 워커 callback 진입 가드(`heartbeatWorkerCallback`의 line 33)와 동일
  /// 조건으로 일관성 유지.
  Future<void> _rescheduleNextDay(int schedHour, int schedMinute,
      {required bool success}) async {
    await getReloadedPrefs();
    final role = await _tokenDs.getUserRole();
    final isAlsoSubject = await _tokenDs.getIsAlsoSubject();
    if (role != 'subject' && !isAlsoSubject) {
      debugPrint(
          '[HeartbeatService] _rescheduleNextDay 스킵 — heartbeat 책임 해제됨 '
          '(role=$role, isAlsoSubject=$isAlsoSubject)');
      return;
    }
    if (Platform.isAndroid) {
      if (success) {
        await HeartbeatWorkerService.schedule(schedHour, schedMinute);
      } else {
        await HeartbeatWorkerService.rescheduleOneOffOnly(schedHour, schedMinute);
      }
    }
  }

  /// 전송 성공 직후 housekeeping (자동/수동/pending 큐 모든 성공 경로 공통):
  ///   - 다음 정시 재예약 (`_rescheduleNextDay`)
  ///   - Android 전송 실패 알림 → 잔존 알림 제거 (성공 경로 한정)
  ///
  /// 실패 경로는 `_rescheduleNextDay`만 직접 호출하며 `cancelSendFailed`는 부르지 않는다
  /// (방금 띄운 `notifySendFailed` 알림을 즉시 지우면 사용자에게 안내가 도달하지 않음).
  ///
  /// [receipt]: 오늘 **예약 안부**(수동 보고 아님)를 보낸 경우 true → Android 조용한 전달 영수증
  /// (`LocalAlarmService.showDeliveredReceipt`, v2 영수증과 같은 칸이라 하나만 남는다). 수동 보고는 화면이
  /// 이미 안내하고, 회복 전송·지난 날짜 보류분은 이 함수를 부르지 않는다.
  Future<void> _onHeartbeatSent(int schedHour, int schedMinute,
      {bool receipt = false}) async {
    // 전송 성공 — one-off + periodic 모두 내일자로 재등록(periodic 재워 배터리 절약).
    await _rescheduleNextDay(schedHour, schedMinute, success: true);
    await LocalAlarmService.cancelSendFailed();
    // 서버 FCM 푸시 subject_safety_net 잔존 알림 제거 (Android 전용).
    // 포그라운드·WorkManager periodic 어느 경로로 성공하든 공통 처리.
    await LocalAlarmService.cancelSubjectSafetyNet();
    // iOS 오늘치 오프라인 폴백 제거 — **앱이 보낸 날**의 오발화 차단.
    // 확장이 보낸 날은 확장 자신이 지우지만(NSE 성공 경로), 이 경로가 없으면
    // 사용자가 앱을 열어 안부가 나간 날 예약시각 +45분에 거짓 안내가 뜬다.
    await LocalAlarmService.clearOfflineFallbackToday();
    if (receipt) await LocalAlarmService.showDeliveredReceipt();
    // iOS 미전송 원본(확장이 못 돈 푸시)을 지우고, receipt면 같은 자리에 전달 완료 알림(버튼)을 올린다.
    await LocalAlarmService.onIosAppSent(receipt: receipt);
  }

  /// 지금 이 isolate의 앱 화면이 사용자에게 보이는가. 워커·알람 isolate는 화면에 붙지 않아
  /// 상태가 없으므로(null) false — 그쪽 실패는 지금처럼 알림을 띄운다. 바인딩이 없으면 false.
  static bool get _appVisible {
    try {
      return WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    } catch (_) {
      return false;
    }
  }

  Future<int?> _getBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return null;
    }
  }

  /// 오늘 자정 ~ 현재 시각의 걸음수 조회 (iOS/Android 공통).
  ///
  /// pedometer_2의 getStepCount(from, to):
  ///   - iOS: CMPedometer.queryPedometerData (M-coprocessor 누적, 7일 보관)
  ///   - Android: Google Fit Local Recording API
  ///
  /// 자동/수동 모두 실제 걸음수를 전송한다. 서버는 `manual=true`일 때
  /// 활동 정보 알림(`message_key=steps`) 생성을 건너뛰므로, 수동 보고 시에도
  /// 이중 알림이 발생하지 않고 일별 걸음수 이력은 정확히 반영된다.
  /// 오늘 자정~현재 누적 걸음수 (권한 거부·조회 실패 시 null).
  ///
  /// [내 걸음수] 버튼처럼 heartbeat 전송과 무관하게 걸음수만 필요한 화면용 공개 창구.
  /// ⚠️ 이 메서드는 **아무것도 전송하지 않는다** — 값을 읽기만 한다.
  Future<int?> readTodaySteps() => _getStepsDelta();

  Future<int?> _getStepsDelta() async {
    try {
      final now = DateTime.now();
      final midnight = DateTime(now.year, now.month, now.day);
      if (!now.isAfter(midnight)) return 0;

      final steps = await p2.Pedometer().getStepCount(from: midnight, to: now)
          .timeout(const Duration(seconds: 3));
      debugPrint('[HeartbeatService] getStepCount $midnight~$now steps=$steps');
      return steps;
    } catch (e) {
      debugPrint('[HeartbeatService] getStepCount 실패: $e');
      return null;
    }
  }

  HeartbeatRequest _fromJson(Map<String, dynamic> json) =>
      HeartbeatRequest(
        deviceId:     json['device_id'] as String,
        timestamp:    json['timestamp'] as String,
        manual:       (json['manual'] as bool?) ?? false,
        stepsDelta:   json['steps_delta'] as int?,
        suspicious:   json['suspicious'] as bool,
        batteryLevel: json['battery_level'] as int?,
        scheduledKey: json['scheduled_key'] as String?,
      );
}
