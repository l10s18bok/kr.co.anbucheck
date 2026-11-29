import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:pedometer_2/pedometer_2.dart' as p2;
import 'package:permission_handler/permission_handler.dart';

import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';

/// 지난 걸음수 채우기 — 안부를 보내지 못한 날의 걸음수를 기기 기록으로 서버에 채운다.
///
/// heartbeat가 나가지 못한 날(망 두절·기기 꺼짐·백그라운드 차단)은 서버에 그날 기록이 없어
/// 걸음수 차트가 0으로 남는다. 기기는 걸음수를 따로 보관하므로(Android Recording API 최대
/// 10일, iOS CMPedometer 최대 7일) 앱이 앞으로 나올 때 지난 일별 값을 서버에 보내면 빈 날이
/// 채워진다. **어느 날이 비었는지는 서버가 판정한다**(이미 값이 있는 날은 덮어쓰지 않음).
///
/// ⚠️ 불변 규칙
/// - **포그라운드 전용**: 콜드 스타트(`FcmService.init`)와 백그라운드 복귀(`onResume`)에서만
///   부른다. 알림 탭은 둘 중 하나로 들어오므로 함께 포함된다. **안부 전송 경로(워커·v2·
///   HeartbeatService)에 넣지 말 것** — 딥 Doze에서 걸음수 조회 한 번에 33초가 걸린 실측이
///   있고, 이 기능 때문에 그날 안부가 늦어지거나 실패하면 본말이 뒤집힌다.
/// - **안부 보고가 아니다**: 서버는 차트 전용 기록만 남기고 last_seen·경고·Push를 건드리지 않는다.
/// - **권한을 요청하지 않는다**: 이미 허용된 경우에만 조회한다(iOS는 미결정 상태에서 조회하면
///   시스템 팝업이 뜬다).
/// - 하루 1회: 성공(HTTP 200)했을 때만 오늘 날짜 마커를 저장한다. 실패하면 다음 진입에서 재시도.
/// - 절대 throw하지 않는다(fire-and-forget).
class StepBackfillService {
  StepBackfillService._();

  /// Android: 어제부터 9일(Recording API 10일 보관보다 하루 적게 — 경계의 부분 데이터 회피).
  static const int androidDays = 9;

  /// iOS: 어제부터 6일(CMPedometer 7일 보관보다 하루 적게).
  static const int iosDays = 6;

  static const _channel = MethodChannel('anbucheck/step_history');

  static bool _running = false;

  /// 오늘 아직 안 했으면 실행한다. 대상자 기능(invite_code)이 없는 기기는 아무것도 하지 않는다.
  static Future<void> runIfDue() async {
    if (_running) return;
    _running = true;
    try {
      final tokenDs = TokenLocalDatasource();
      final deviceToken = await tokenDs.getDeviceToken();
      final inviteCode = await tokenDs.getInviteCode();
      if (deviceToken == null || inviteCode == null || inviteCode.isEmpty) return;

      final today = _ymd(DateTime.now());
      if (await tokenDs.getLastStepBackfillDate() == today) return;

      final days = Platform.isAndroid ? await _readAndroid() : await _readIos();
      if (days == null) return; // 권한 없음·조회 실패 — 다음 진입에서 재시도
      if (days.isEmpty) {
        // 기기에 남은 기록이 하나도 없다 — 오늘은 더 할 일이 없다.
        await tokenDs.saveLastStepBackfillDate(today);
        return;
      }

      final filled = await DeviceRemoteDatasource().backfillSteps(deviceToken, days);
      await tokenDs.saveLastStepBackfillDate(today);
      debugPrint('[StepBackfill] 보냄 ${days.length}일, 채움 $filled');
    } catch (e) {
      debugPrint('[StepBackfill] 실패: $e');
    } finally {
      _running = false;
    }
  }

  /// Android: 네이티브(StepHistoryReader)에서 일별 묶음 조회 1회. 기록 없는 날(null)은 뺀다.
  static Future<Map<String, int>?> _readAndroid() async {
    if (!await Permission.activityRecognition.status.isGranted) return null;
    final raw = await _channel.invokeMethod<Map<Object?, Object?>>('readDaily', {'days': androidDays});
    if (raw == null) return null;
    final result = <String, int>{};
    raw.forEach((k, v) {
      if (k is String && v is int) result[k] = v;
    });
    return result;
  }

  /// iOS: CMPedometer는 기간마다 조회해야 하므로 하루씩. 조회 실패한 날은 뺀다.
  static Future<Map<String, int>?> _readIos() async {
    if (!await Permission.sensors.status.isGranted) return null;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final pedometer = p2.Pedometer();
    final result = <String, int>{};
    for (var i = 1; i <= iosDays; i++) {
      final start = DateTime(todayStart.year, todayStart.month, todayStart.day - i);
      final end = DateTime(todayStart.year, todayStart.month, todayStart.day - i + 1);
      try {
        final steps = await pedometer.getStepCount(from: start, to: end).timeout(const Duration(seconds: 3));
        result[_ymd(start)] = steps;
      } catch (_) {}
    }
    return result;
  }

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
