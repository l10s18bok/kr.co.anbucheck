import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/emergency_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/location_share_remote_datasource.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 안부 알림 탭으로 현재 위치를 보호자에게 공유한다 (iOS·Android 공통).
///
/// 2026-12-11 사용자 결정 — **사용자가 "예"를 분명히 했을 때만** 위치가 나간다(실수로 탭해 나가지 않게):
/// - **전달 완료 알림**(iOS 확장 영수증·Android 영수증·v2 영수증)의 **[📍 위치 전달하기] 버튼** → 확인 없이 바로
///   보낸다. 버튼이 곧 "예"다. 본문 탭은 앱만 연다(위치도, 묻는 스낵바도 없음). 날짜(오늘/어제)로 나누지 않는다.
///   버튼은 알림에 달려 있어 앱이 뜨기 전에 고른다 — iOS는 알림을 길게 눌러야 보여 본문이 그 방법을 안내한다.
/// - **미전송 알림**(서버 안전망·iOS 오프라인·전송 실패 등) → 기존 흐름(안부 자동 재전송)은 그대로 두고,
///   "현재 위치도 보호자에게 전달할까요?"를 한 번 묻는다.
///   버튼·본문·미전송 판정은 진입점(`FcmService._noteHeartbeatTap`)이 한다.
///
/// ⚠️ **안부 전송 경로와 섞지 않는다.** `HeartbeatService`를 부르지 않고, 오늘 보냈다는 표시·워커 예약·
/// 보류 큐를 건드리지 않는다 — 위치 공유는 정시 안부를 소비하지 않는다. 서버도 last_seen을 밀지 않는다.
/// 위치는 화면이 켜진 상태(알림 탭으로 앱이 뜬 뒤)에서만 1회 얻는다 — 백그라운드 위치 권한을 쓰지 않는다.
///
/// 탭 진입점(콜드 스타트·백그라운드·포그라운드, iOS·Android·v2)이 여러 갈래라, 진입점은 [noteTap]으로
/// 표시만 남기고 실제 처리는 [consumePendingTap] 한 곳에서 한다. 소비는 탭 처리 직후와 홈 컨트롤러의
/// 안부 재확인 직후 양쪽에서 시도하고, 먼저 도착한 쪽이 한 번만 처리한다.
class LocationShareService {
  LocationShareService._();

  static _PendingTap _pending = _PendingTap.none;
  static DateTime? _notedAt;
  static bool _busy = false;
  static DateTime? _lastShareTapAt;

  /// 방금(몇 초 안) [📍 위치 전달하기] 버튼 탭을 표시했는가 — 소비해도 지워지지 않는다.
  /// iOS는 같은 탭이 두 경로(AppDelegate 채널·firebase)로 올 수 있어, 나중 경로가 본문 탭으로 오인해
  /// 안부 홈으로 화면을 옮기지 않게 하는 데 쓴다(`FcmService._noteHeartbeatTap`).
  static bool get sharedRecently =>
      _lastShareTapAt != null &&
      DateTime.now().difference(_lastShareTapAt!) < const Duration(seconds: 10);

  /// 표시의 유효 시간. 탭 직후 처리되지 못한 표시가 남아 있다가 한참 뒤 아무 화면 복귀에서
  /// **탭 없이** 위치가 나가는 일을 막는다.
  static const _maxAge = Duration(minutes: 2);

  /// 안부 알림 탭 표시. [share]=true는 전달 완료 알림의 [📍 위치 전달하기] 버튼 — 물어보기 표시보다 우선한다.
  static void noteTap({required bool share}) {
    if (share) {
      _pending = _PendingTap.share;
      _lastShareTapAt = DateTime.now();
    } else if (_pending == _PendingTap.none) {
      _pending = _PendingTap.ask;
    }
    _notedAt = DateTime.now();
    debugPrint('[LocationShare] 탭 표시: $_pending');
  }

  /// 표시된 탭이 있으면 1회 처리한다. 화면(스플래시 이후 라우트)이 준비될 때까지 잠깐 기다린다.
  static Future<void> consumePendingTap() async {
    if (_pending == _PendingTap.none) return;
    final ready = await _waitForUi();
    final pending = _pending;
    final notedAt = _notedAt;
    if (pending == _PendingTap.none) return; // 기다리는 사이 다른 쪽이 처리했다
    _pending = _PendingTap.none;
    _notedAt = null;
    // 화면이 끝내 준비되지 않았거나 오래된 표시면 버린다 — 남겨 두면 나중에 탭 없이 위치가 나간다.
    if (!ready) return;
    if (notedAt == null || DateTime.now().difference(notedAt) > _maxAge) {
      debugPrint('[LocationShare] 오래된 탭 표시 폐기');
      return;
    }

    if (pending == _PendingTap.share) {
      // 보낸 뒤에도 전달 완료 알림은 지우지 않는다(2026-12-11) — 사용자가 지울 때까지 남아 다시 보낼 수 있다.
      await _share();
    } else {
      // 나를 위한 안부를 쓰는 사람의 알림 탭은 "괜찮아요" 확인이다 — 같은 때 위치까지 묻지 않는다.
      if (Get.isRegistered<SelfCareService>() && Get.find<SelfCareService>().isActive) return;
      final ok = await _askConfirm();
      if (ok) await _share();
    }
  }

  static Future<bool> _waitForUi() async {
    for (var i = 0; i < 50; i++) {
      if (Get.context != null && Get.currentRoute != AppRoutes.splash) return true;
      await Future.delayed(const Duration(milliseconds: 300));
    }
    return false;
  }

  /// ⚠️ 다이얼로그로 되돌리지 말 것(2026-12-09 사용자 결정). 같은 때 안부 홈 상태 카드가 강조되는데,
  /// 다이얼로그는 라우트라 카드가 재생을 건너뛰고 글래스 배경이 카드를 가렸다. 버튼 스낵바는
  /// 글래스 배경 없이 띄워 카드 강조와 함께 보인다. 결과 스낵바([_notify])도 같은 이유로 배경 없음.
  static Future<bool> _askConfirm() {
    return AppSnackbar.confirm(
      'location_share_dialog_body'.tr,
      confirmLabel: 'location_share_send'.tr,
      cancelLabel: 'common_cancel'.tr,
    );
  }

  static void _notify(String text) => AppSnackbar.message(text, scrim: false);

  static Future<void> _share() async {
    if (_busy) return;
    _busy = true;
    try {
      final tokenDs = TokenLocalDatasource();
      final deviceToken = await tokenDs.getDeviceToken();
      final deviceId = await tokenDs.getDeviceId();
      if (deviceToken == null || deviceId == null) return;

      // 긴급 버튼과 같은 획득 방식(권한 요청 → lastKnown → getCurrent 10초). 실패하면 null.
      final location = await captureEmergencyLocation();
      if (location == null) {
        _notify('location_share_no_location'.tr);
        return;
      }

      final sent = await LocationShareRemoteDatasource(deviceToken).send(deviceId, location);
      if (sent.saved && Get.isRegistered<SelfCareService>()) {
        unawaited(Get.find<SelfCareService>().load());
      }
      // 연락받을 분이 없으면 함께 보낼 연락도 없다
      final solo = Get.isRegistered<SelfCareService>() && (Get.find<SelfCareService>().entity.value?.isSolo ?? false);
      _notify(sent.guardians > 0
          ? [
              'location_share_sent'.tr,
              if (sent.saved) 'self_care_location_saved_too'.tr,
            ].join('\n')
          : sent.saved
              ? [
                  'self_care_location_saved'.tr,
                  if (!solo) 'self_care_location_saved_note'.tr,
                ].join('\n')
              : 'location_share_no_guardian'.tr);
    } catch (e) {
      debugPrint('[LocationShare] 전송 실패: $e');
      _notify('location_share_failed'.tr);
    } finally {
      _busy = false;
    }
  }
}

enum _PendingTap { none, share, ask }
