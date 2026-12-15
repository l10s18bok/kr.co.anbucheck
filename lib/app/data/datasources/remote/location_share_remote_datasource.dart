import 'package:anbucheck/app/core/network/api_client_factory.dart';
import 'package:anbucheck/app/core/network/api_endpoints.dart';
import 'package:anbucheck/app/data/datasources/remote/emergency_remote_datasource.dart';

/// POST /api/v1/location-share — 대상자가 안부 알림을 탭해 현재 위치만 보호자에게 보낸다.
///
/// ⚠️ 안부 보고가 아니다. 서버는 last_seen·경고 상태를 건드리지 않고, 위치를 알림 기록에
/// 남긴 뒤 보호자에게 위치 공유 Push만 보낸다(긴급 위치와 같은 자정 삭제 정책).
class LocationShareRemoteDatasource {
  final Map<String, String> _auth;

  LocationShareRemoteDatasource(String deviceToken)
      : _auth = {'Authorization': 'Bearer $deviceToken'};

  /// [guardians] = 연결된 보호자 수(0이면 보호자에게 발송하지 않았다).
  /// [saved] = 나를 위한 안부의 "마지막 위치"로 저장했는가.
  /// 실패하면 예외를 던진다.
  Future<({int guardians, bool saved})> send(String deviceId, EmergencyLocation location) async {
    final result = await ApiClientFactory.instance.post<Map<String, dynamic>>(
      ApiEndpoints.locationShare,
      {'device_id': deviceId, 'location': location.toJson()},
      headers: _auth,
    );
    if (!result.isOk) {
      throw Exception('위치 공유 실패 (${result.statusCode})');
    }
    final guardians = result.body?['guardians'];
    return (
      guardians: guardians is num ? guardians.toInt() : 0,
      saved: result.body?['saved'] == true,
    );
  }
}
