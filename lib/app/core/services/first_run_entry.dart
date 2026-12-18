import 'package:get/get.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/user_remote_datasource.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 처음 시작하는 곳 — 설치 직후, 탈퇴 뒤, 로그인 정보가 사라진 뒤(401 복구 실패).
///
/// 2026-12-18부터 **모드 선택 화면이 없다**(최종보고 §1-8·§5). 모두 보호자로 가입하고, 자기 안부를 보내려면
/// 보호자 화면에서 [내 안전 코드 생성]을 누른다(두 플랫폼 모두 버튼 — 자동으로 만들지 않는다).
///
/// 예전 모드 선택 화면이 하던 **기존 역할 확인**은 여기서 한다(서버 조회만, 데이터 수정 없음):
/// - 이 기기가 이미 **대상자(옛 S 모드)**로 가입돼 있으면 그대로 대상자로 이어 간다 — 재설치한 옛 대상자의
///   계정·보호자 연결을 지우지 않는다(새로 S로 가입하는 길만 없앴다).
/// - 보호자로 가입돼 있고 안전 코드가 있으면(G+S 재설치) 권한 화면이 대상자 권한도 묻게 한다.
/// 조회에 실패하면 보호자로 진행한다(서버 오류에도 시작할 수 있게 — 예전과 같다).
class FirstRunEntry {
  FirstRunEntry._();

  static bool _running = false;

  /// [replaceAll]이 true면 지금까지의 화면을 모두 닫고(탈퇴·401), false면 현재 화면만 바꾼다(스플래시).
  static Future<void> start({bool replaceAll = true}) async {
    if (_running) return;
    _running = true;
    var args = <String, dynamic>{'mode': 'guardian'};
    try {
      final deviceId = await TokenLocalDatasource().getOrCreateDeviceId();
      final check = await UserRemoteDatasource().checkDevice(deviceId);
      final exists = check['exists'] as bool? ?? false;
      final role = check['role'] as String?;
      final hasInviteCode = check['has_invite_code'] as bool? ?? false;
      if (exists && role == 'subject') {
        args = {'mode': 'subject'};
      } else if (exists && role == 'guardian' && hasInviteCode) {
        args = {'mode': 'guardian', 'isAlsoSubject': true};
      }
    } catch (_) {
      // 서버 오류 — 보호자로 진행
    } finally {
      _running = false;
    }
    if (replaceAll) {
      Get.offAllNamed(AppRoutes.permission, arguments: args);
    } else {
      Get.offNamed(AppRoutes.permission, arguments: args);
    }
  }
}
