import 'package:get/get.dart';
import 'package:anbucheck/app/core/network/api_client_factory.dart';
import 'package:anbucheck/app/core/network/api_endpoints.dart';
import 'package:anbucheck/app/core/network/api_response.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';

/// /api/v1/self-care — "나를 위한 안부"
///
/// ⚠️ 안부 보고(heartbeat)와 **별개 경로**다. `HeartbeatService`·보류 큐·예약을 건드리지 않는다.
/// 상태 코드는 [SelfCareException]으로 바꿔 던진다.
class SelfCareRemoteDatasource {
  final TokenLocalDatasource _tokenDs;

  SelfCareRemoteDatasource(this._tokenDs);

  Future<Map<String, dynamic>> get() async =>
      _read(await ApiClientFactory.instance.get<dynamic>(
        '${ApiEndpoints.selfCare}?locale=$locale', // 나라 이름을 앱 언어로 받는다
        headers: await _auth(),
      ));

  Future<Map<String, dynamic>> save(Map<String, dynamic> body) async =>
      _read(await ApiClientFactory.instance.put<dynamic>(ApiEndpoints.selfCare, body, headers: await _auth()));

  Future<void> stop() async =>
      _read(await ApiClientFactory.instance.delete<dynamic>(ApiEndpoints.selfCare, headers: await _auth()));

  /// [badRequest]는 400의 뜻 — 인증번호 확인만 "틀림"이고 나머지는 그냥 실패다.
  Future<Map<String, dynamic>> post(
    String url, {
    Map<String, dynamic> body = const {},
    SelfCareError badRequest = SelfCareError.failed,
  }) async =>
      _read(
        await ApiClientFactory.instance.post<dynamic>(url, body, headers: await _auth()),
        badRequest: badRequest,
      );

  Future<Map<String, String>> _auth() async {
    final token = await _tokenDs.getDeviceToken();
    if (token == null) throw const SelfCareException(SelfCareError.failed);
    return {'Authorization': 'Bearer $token'};
  }

  /// 지금 앱이 쓰는 언어 — 결과 문구·보낼 내용·나라 이름의 언어를 서버가 고르는 데 쓴다.
  static String get locale => (Get.locale ?? Get.deviceLocale)?.toString() ?? 'en_US';

  Map<String, dynamic> _read(ApiResult<dynamic> result, {SelfCareError badRequest = SelfCareError.failed}) {
    if (result.isOk) {
      final body = result.body;
      return body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
    }
    throw SelfCareException(switch (result.statusCode) {
      null => SelfCareError.network,
      400 => badRequest,
      402 => SelfCareError.subscriptionRequired,
      404 => SelfCareError.unsupported,
      409 => SelfCareError.limit,
      410 => SelfCareError.codeExpired,
      429 => SelfCareError.tooMany,
      _ => SelfCareError.failed,
    });
  }
}
