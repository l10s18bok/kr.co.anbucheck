import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart' show todayActivityLabel;
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/services/subscription_service.dart';
import 'package:anbucheck/app/core/services/guardian_subject_service.dart';
import 'package:anbucheck/app/domain/entities/notification_entity.dart';
import 'package:anbucheck/app/domain/usecases/delete_all_notifications_usecase.dart';
import 'package:anbucheck/app/domain/usecases/get_notifications_usecase.dart';

export 'package:anbucheck/app/domain/entities/notification_entity.dart'
    show NotificationEntity, AlertLevel;

/// 보호자 알림 목록 컨트롤러 — 당일 서버 알림만 표시
class GuardianNotificationsController extends BaseController {
  final GetNotificationsUseCase _getNotifications;
  final DeleteAllNotificationsUseCase _deleteAllNotifications;

  GuardianNotificationsController(
      this._getNotifications, this._deleteAllNotifications);

  final notifications = <NotificationEntity>[].obs;

  /// 걸음수 비공개 대상자의 초대 코드 — 이들의 '정보'(message_key=steps) 카드는 걸음수 대신
  /// 그날 활동량("오늘 활동량 : 활동적")으로 그린다(2026-12-12 — 보호자 Push와 같은 내용, 숫자는 숨김).
  ///
  /// 서버는 비공개여도 이 카드를 계속 저장한다(표시만 바꾸는 기능, 다시 공개하면 지난 카드도 걸음수로 보인다).
  /// 공개 여부는 대시보드와 같은 `/subjects` 캐시(GuardianSubjectService)에서 읽는다. 그 캐시가 아직
  /// 없거나 대상자를 모르면 공개로 본다 — 서버 기본값(공개)과 같은 쪽으로 둔다.
  /// Obx 안에서 읽으면 알림 목록과 대상자 목록 양쪽 변화에 다시 그려진다.
  static Set<String> get privateStepsCodes {
    if (!Get.isRegistered<GuardianSubjectService>()) return const {};
    return Get.find<GuardianSubjectService>()
        .subjects
        .where((s) => !s.shareSteps)
        .map((s) => s.inviteCode)
        .toSet();
  }

  /// 화면에 그릴 목록 — 비공개 대상자의 걸음수 카드 중 **활동량 등급을 낼 수 없는 것**(걸음수를 못 읽음)만 뺀다.
  /// 걸음수를 그대로 보일 수는 없으므로.
  List<NotificationEntity> get visibleNotifications => visibleOf(notifications);

  /// [visibleNotifications]와 같은 규칙 — 알림 탭 판단([FcmService.shouldOpenNotificationList])도 이걸로
  /// "화면에 보일 카드가 있는가"를 본다.
  static List<NotificationEntity> visibleOf(List<NotificationEntity> list) {
    final hidden = privateStepsCodes;
    if (hidden.isEmpty) return list;
    return list
        .where((n) => !(n.messageKey == 'steps' &&
            hidden.contains(n.inviteCode) &&
            todayActivityLabel(NumberText.parse(n.messageParams?['steps'])) == null))
        .toList();
  }

  /// 알림 탭 판단이 방금 받은 목록 — 알림 화면이 열리며 같은 목록을 다시 조회하지 않게 [load]가 한 번 쓴다.
  static List<NotificationEntity>? _handedOff;
  static DateTime? _handedOffAt;

  /// 받은 지 30초 안의 목록만 쓴다 — 그보다 오래되면 [load]가 평소처럼 새로 조회한다.
  static void handOff(List<NotificationEntity> list) {
    _handedOff = list;
    _handedOffAt = DateTime.now();
  }

  /// 넘긴 목록을 쓰지 않게 됐을 때(알림 화면으로 가지 않음·오늘 온 알림 탭) 버린다.
  static void dropHandOff() {
    _handedOff = null;
    _handedOffAt = null;
  }

  static List<NotificationEntity>? _takeHandOff() {
    final list = _handedOff;
    final at = _handedOffAt;
    _handedOff = null;
    _handedOffAt = null;
    if (list == null || at == null) return null;
    if (DateTime.now().difference(at) > const Duration(seconds: 30)) return null;
    return list;
  }

  final _sub = Get.find<SubscriptionService>();

  /// 구독 활성 ever 워커. lazyPut 컨트롤러라 재방문 시 누적되지 않도록 onClose에서 dispose.
  Worker? _subWorker;

  @override
  void onInit() {
    super.onInit();
    load();
    // 구독 활성 전환 자동 반영 — 재구독 시 즉시 재조회, 만료 시 목록 비움.
    _subWorker = ever(_sub.isActive, (active) {
      if (active) {
        load();
      } else {
        notifications.clear();
      }
    });
  }

  @override
  void onClose() {
    _subWorker?.dispose();
    super.onClose();
  }

  /// 백그라운드 → 포그라운드 복귀 시 목록 재조회.
  /// iOS에서 알림 페이지를 띄운 채 화면이 잠겼다가 잠김화면 알림 탭으로 복귀하는 경우,
  /// 탭 라우팅(_routeToNotifications)이 신뢰성 있게 발화하지 않아 새 알림이 반영되지
  /// 않던 문제 대응 — 홈/대시보드 컨트롤러와 동일하게 resume마다 fresh 로드한다.
  @override
  void onResumed() {
    super.onResumed();
    load();
  }

  Future<void> load() async {
    // 구독 만료 — 알림 목록 통신 차단 + 비움. 재구독 시 ever가 재조회.
    if (!_sub.isActive.value) {
      notifications.clear();
      return;
    }
    final handed = _takeHandOff();
    if (handed != null) {
      notifications.value = List.of(handed)
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
      return;
    }
    if (isLoading) return;
    isLoading = true;
    try {
      final list = await _getNotifications();
      notifications.value = list
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    } catch (e) {
      // 실패 시 기존 목록 유지 — 장시간 잠금 해제 직후 네트워크가 준비되지 않아
      // 요청이 실패해도 화면에 표시 중이던 알림이 사라지지 않도록 한다.
      // 처음 로드(목록이 비어있는 초기 상태)면 빈 상태를 그대로 유지.
    } finally {
      isLoading = false;
    }
  }

  Future<void> deleteAll() async {
    if (isLoading || notifications.isEmpty) return;
    isLoading = true;
    try {
      await _deleteAllNotifications();
      notifications.clear();
    } catch (_) {
      AppSnackbar.show('common_error'.tr, 'notifications_delete_failed'.tr);
    } finally {
      isLoading = false;
    }
  }
}
