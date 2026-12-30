import 'package:flutter/foundation.dart';

import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';

/// 대상자가 앱을 열었다는 사실만 서버에 알린다 — 보호자에게 경고가 떠 있으면 서버가 풀고 "정상 복귀"를 1회 보낸다.
///
/// 경고는 사람 흔적이 있는 안부가 도착해야 풀리는데, 오늘 안부가 이미 "활동 기록 없음"으로 갔으면 앱을 열어도
/// 새 안부가 나가지 않아 무사한데도 경고가 남는다(2026-12-23).
///
/// ⚠️ 불변 규칙
/// - **안부 보고가 아니다**: `HeartbeatService`·보류 큐·전송 마커·예약을 건드리지 않는다.
/// - **부를지 말지를 기기에서 판단하지 않는다**: "오늘 보냄" 기록·하루 1회 표시로 거르지 말 것. 폰의 기록은 서버와
///   어긋날 수 있고, 오전에 열었어도 저녁 안부 뒤에 뜬 경고는 다시 풀어야 한다. 풀 것이 있는지는 서버가 정한다.
/// - 오늘 안부 전송을 **먼저** 끝낸 뒤 부른다(호출부 두 컨트롤러).
/// - 실패는 조용히 넘긴다 — 앱을 열 때마다 부르므로 다음에 열 때 다시 간다.
class AppOpenService {
  AppOpenService._();

  static Future<void> report({
    Future<String?> Function()? readToken,
    Future<void> Function(String deviceToken)? send,
  }) async {
    try {
      final deviceToken = await (readToken ?? TokenLocalDatasource().getDeviceToken)();
      if (deviceToken == null) return;
      await (send ?? DeviceRemoteDatasource().reportAppOpened)(deviceToken);
    } catch (e) {
      debugPrint('[AppOpen] 알리지 못함: $e');
    }
  }
}
