import 'package:anbucheck/app/core/network/api_client_factory.dart';
import 'package:anbucheck/app/core/network/api_endpoints.dart';
import 'dart:io';

import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/device_timezone.dart';

/// 기기 관련 원격 저장소
class DeviceRemoteDatasource {
  Map<String, String> _auth(String token) => {'Authorization': 'Bearer $token'};

  /// 기기 locale 문자열 반환 (예: 'ko_KR', 'en_US').
  String _localeString() {
    final locale = Get.deviceLocale;
    if (locale == null) return 'en_US';
    final lang = locale.languageCode;
    final country = locale.countryCode ?? '';
    return country.isNotEmpty ? '${lang}_$country' : lang;
  }

  /// PUT /api/v1/devices/fcm-token — FCM 토큰 + locale 갱신
  Future<void> updateFcmToken(String deviceToken, String fcmToken) async {
    final result = await ApiClientFactory.instance.put<dynamic>(
      ApiEndpoints.devicesFcmToken,
      {
        'fcm_token': fcmToken,
        'locale': _localeString(),
          // 서버 트리거 푸시를 앱이 받아 직접 전송할 수 있는가(능력 플래그).
          // iOS: Notification Service Extension / Android: FCM v2 onNotificationReceived
          // (AnbuMessagingService, 2026-11-28~). 서버 대상 선택은 항상 platform으로 나눈다.
          // 서버는 이 값이 true인 기기에만 예약시각 heartbeat 트리거 푸시를 보낸다.
          // ⚠️ 게이팅은 선택이 아니라 전제조건이다 — 확장이 없는 구버전 iOS 앱은
          // gs_deadman 로컬 알림을 그대로 갖고 있어, 푸시까지 받으면 같은 시각에
          // 알림이 2개 뜬다(대상이 고령 사용자라 그 혼란은 이 앱이 없애려는 문제다).
        'supports_push_heartbeat': Platform.isIOS || Platform.isAndroid,
        // 기기 현재 시간대 — 보호자 기기는 heartbeat를 보내지 않으므로 이 경로가 보호자
        // 방해금지(DND) 판정 시간대를 갱신하는 유일한 수단이다. 조회 실패면 싣지 않는다.
        if (DeviceTimezone.current != null) 'timezone': DeviceTimezone.current,
      },
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('FCM 토큰 갱신 실패 (${result.statusCode})');
    }
  }

  /// POST /api/v1/devices/me/steps — [내 걸음수] 버튼: 당일 누적 걸음수 적재 + 30일 이력 수신
  ///
  /// ⚠️ **안부 보고가 아니다.** 서버는 last_seen을 갱신하지 않고 보호자 Push도 보내지
  /// 않는다 — 걸음수 확인이 안부 보고를 대신하면 미수신 체크(+2h)와 보호자 경고가
  /// 조용히 사라진다. 안부 전송은 HeartbeatService가 단독으로 담당한다.
  Future<List<int?>> syncMySteps(
    String deviceToken,
    int stepsDelta, {
    int days = 30,
  }) async {
    final result = await ApiClientFactory.instance.post<dynamic>(
      ApiEndpoints.devicesMeSteps,
      {'steps_delta': stepsDelta, 'days': days},
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('걸음수 동기화 실패 (${result.statusCode})');
    }
    final body = Map<String, dynamic>.from(result.body as Map);
    final raw = (body['step_history'] as List?) ?? const [];
    return raw.map((e) => e == null ? null : (e as num).toInt()).toList();
  }

  /// POST /api/v1/devices/me/steps-backfill — 지난 걸음수 채우기.
  ///
  /// [days]는 날짜(yyyy-MM-dd) → 걸음수. 기기에 기록이 없는 날은 넣지 않는다.
  /// 서버가 값이 없는 지난 날만 채우며, 채운 날짜 목록을 돌려준다.
  /// ⚠️ 안부 보고가 아니다 — 서버는 last_seen·경고·보호자 Push를 건드리지 않는다.
  Future<List<String>> backfillSteps(String deviceToken, Map<String, int> days) async {
    final result = await ApiClientFactory.instance.post<dynamic>(
      ApiEndpoints.devicesMeStepsBackfill,
      {
        'days': [
          for (final e in days.entries) {'date': e.key, 'steps': e.value},
        ],
      },
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('지난 걸음수 채우기 실패 (${result.statusCode})');
    }
    final body = Map<String, dynamic>.from(result.body as Map);
    return ((body['filled'] as List?) ?? const []).map((e) => e.toString()).toList();
  }

  /// POST /api/v1/devices/me/app-opened — 대상자가 앱을 열었음을 알린다(AppOpenService 전용).
  Future<void> reportAppOpened(String deviceToken) async {
    final result = await ApiClientFactory.instance.post<dynamic>(
      ApiEndpoints.devicesMeAppOpened,
      const <String, dynamic>{},
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('앱 열기 알림 실패 (${result.statusCode})');
    }
  }

  /// GET /api/v1/devices/me — 내 기기 정보 조회 (heartbeat 시각, last_seen)
  Future<Map<String, dynamic>> getMyDevice(String deviceToken) async {
    final result = await ApiClientFactory.instance.get<dynamic>(
      ApiEndpoints.devicesMe,
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('기기 정보 조회 실패 (${result.statusCode})');
    }
    return Map<String, dynamic>.from(result.body as Map);
  }

  /// PUT /api/v1/devices/me/share-steps — 보호자에게 걸음수를 보여 줄지(시각 설정 창의 스위치).
  /// ⚠️ 표시만 바꾼다(서버 Push 본문·보호자 앱 카드). 예약시각·heartbeat와 무관 — 이 호출 뒤에
  /// 예약 재설정·lastScheduledKey 초기화를 하지 말 것.
  Future<void> updateShareSteps(String deviceToken, bool shareSteps) async {
    final result = await ApiClientFactory.instance.put<dynamic>(
      ApiEndpoints.devicesMeShareSteps,
      {'share_steps': shareSteps},
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('걸음수 공개 설정 실패 (${result.statusCode})');
    }
  }

  /// GET /api/v1/subscription — 보호자 구독 상태 조회 (plan, expires_at, days_remaining)
  Future<Map<String, dynamic>> getSubscription(String deviceToken) async {
    final result = await ApiClientFactory.instance.get<dynamic>(
      ApiEndpoints.subscription,
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('구독 정보 조회 실패 (${result.statusCode})');
    }
    return Map<String, dynamic>.from(result.body as Map);
  }

  /// PUT /api/v1/devices/{device_id}/heartbeat-schedule — heartbeat 시각 변경
  /// 서버 PRD는 PATCH이나 PUT으로도 동작하도록 서버에서 처리
  Future<void> updateHeartbeatSchedule(
    String deviceToken,
    String deviceId,
    int hour,
    int minute,
  ) async {
    final result = await ApiClientFactory.instance.put<dynamic>(
      ApiEndpoints.heartbeatSchedule(deviceId),
      {'heartbeat_hour': hour, 'heartbeat_minute': minute},
      headers: _auth(deviceToken),
    );
    if (!result.isOk) {
      throw Exception('heartbeat 시각 변경 실패 (${result.statusCode})');
    }
  }
}
