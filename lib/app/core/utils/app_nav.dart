import 'package:get/get.dart';
import 'package:anbucheck/app/core/widgets/split_shell.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 보호자 화면 이동 헬퍼 — 분할 화면(폴더블 펼침)에서 오른쪽 pane으로 보내기 위한 단일 진입점.
///
/// 화면(페이지) 이동에만 쓴다. 대화상자 닫기(`Get.back` + result)는 그대로 `Get.back`을 쓸 것 —
/// 대화상자는 루트 오버레이 위에 있어 pane Navigator로 pop하면 엉뚱한 화면이 닫힌다.
///
/// 1단계: 분할이 비활성이라 [paneId]가 항상 null → `Get.*` 호출과 동작이 완전히 같다.
class AppNav {
  AppNav._();

  /// 분할 중일 때 오른쪽 pane의 `Get.nestedKey` id. null이면 루트 Navigator(기존 동작).
  static int? paneId;

  /// 오른쪽 pane에 마지막으로 연 페이지의 arguments. `Get.arguments`는 **루트** 내비게이터의 현재
  /// 라우트 값이라 pane 안 페이지에서는 읽히지 않는다(긴급 위치 페이지가 "No location available"로 나온
  /// 원인). pane 라우트가 만들어질 때 [SplitShell]이 여기에 담는다.
  static Object? paneArguments;

  /// 페이지가 자기 arguments를 읽는 단일 진입점 — pane 안이면 pane 값, 아니면 `Get.arguments`.
  static Object? get arguments => paneId != null && paneArguments != null ? paneArguments : Get.arguments;

  /// 분할 가능 상태로 대시보드가 최상단에 있는가 — 푸시 탭이 오른쪽 pane에 열릴 수 있는 조건.
  static bool get paneActive =>
      paneId != null && Get.currentRoute == AppRoutes.guardianDashboard;

  /// 콜드 스타트 푸시 탭: 대시보드 직후엔 셸이 pane을 아직 켜지 않았을 수 있어 잠시 기다린다.
  /// 분할 불가(폰·접힘)면 기다림 없이 기존처럼 루트에 push.
  static Future<void> pushFromLaunch(String route, {dynamic arguments}) async {
    for (var i = 0; i < 20 && paneId == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (paneActive) {
      await offNamed(route, arguments: arguments);
    } else {
      await Get.toNamed(route, arguments: arguments);
    }
  }

  static Future<T?>? toNamed<T>(String route, {dynamic arguments}) =>
      Get.toNamed<T>(route, arguments: arguments, id: paneId);

  /// pane 모드에서는 pane 스택 맨 아래(빈 시작 화면)만 남기고 교체 — 탭 전환이 스택에 쌓이지 않게.
  static Future<T?>? offNamed<T>(String route, {dynamic arguments}) {
    if (paneId != null) {
      return Get.offNamedUntil<T>(
        route,
        (r) => r.isFirst,
        arguments: arguments,
        id: paneId,
      );
    }
    // 접힌 화면에서 연 페이지 밑에 대시보드가 이미 살아 있으면(분할에서 접어 `_openPaneAsFullPage`로 페이지를
    // 위에 얹은 경우) 새 대시보드로 교체하지 말고 그 대시보드로 돌아간다. 교체하면 대시보드가 둘이 되고
    // pane Navigator는 밑의 옛 셸이 쥐고 있어, 펼친 뒤 탭을 눌러도 보이지 않는 옛 셸로만 열렸다(2026-10-26).
    if (route == AppRoutes.guardianDashboard && splitShellAlive) {
      Get.until((r) => r.settings.name == AppRoutes.guardianDashboard);
      return null;
    }
    return Get.offNamed<T>(route, arguments: arguments);
  }

  /// 연결 화면으로 — 그 사이의 화면(등록·대상자 추가)은 걷어 내 뒤로 가도 돌아가지 않게 한다.
  /// 스택에 연결 화면이 이미 있으면 새로 만들지 않고 그 화면으로 돌아간다(같은 컨트롤러를 쓰는 페이지가
  /// 둘이 되면 스크롤 컨트롤러 충돌이 난다).
  static void offToConnection() {
    const route = AppRoutes.guardianConnectionManagement;
    final nav = paneId != null ? Get.nestedKey(paneId)?.currentState : Get.key.currentState;
    if (nav == null) return;
    var found = false;
    nav.popUntil((r) {
      if (r.settings.name == route) found = true;
      return found || r.isFirst;
    });
    if (!found) offNamed<void>(route);
  }

  static void back<T>({T? result}) {
    final id = paneId;
    if (id != null) {
      // pane에서는 Navigator를 직접 pop한다. `Get.back`은 스낵바가 떠 있으면 페이지가 아니라
      // 스낵바만 닫고 끝내서(GetX 4.x 호환 코드) 연결 성공 직후 화면이 안 닫힐 수 있다.
      final nav = Get.nestedKey(id)?.currentState;
      if (nav != null && nav.canPop()) nav.pop<T>(result);
      return;
    }
    Get.back<T>(result: result);
  }
}
