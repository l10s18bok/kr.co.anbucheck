import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/emergency_remote_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/location_share_remote_datasource.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

/// 안부 알림 탭으로 현재 위치를 보호자에게 공유한다 (iOS·Android 공통).
///
/// - **오늘의 전달 완료 알림**(iOS 확장 영수증·Android 영수증·v2 영수증)을 탭했으면 → 확인 없이 바로 보낸다.
///   알림 본문이 "이 알림을 터치하면 현재 위치도 보호자에게 전달됩니다"라고 미리 알린다(2026-12-07 사용자 결정).
/// - **미전송 알림**(서버 안전망·iOS 오프라인·전송 실패 등)이나 **어제 이전 전달 완료 알림**을 탭했으면 →
///   기존 흐름(안부 자동 재전송)은 그대로 두고, "현재 위치도 보호자에게 전달할까요?"를 한 번 묻는다.
///   오늘/어제 판정은 진입점(`FcmService`)이 영수증에 실린 날짜로 한다.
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

  /// 표시의 유효 시간. 탭 직후 처리되지 못한 표시가 남아 있다가 한참 뒤 아무 화면 복귀에서
  /// **탭 없이** 위치가 나가는 일을 막는다.
  static const _maxAge = Duration(minutes: 2);

  /// 안부 알림 탭 표시. [receipt]=true는 오늘의 전달 완료 알림 — 미전송 표시보다 우선한다.
  static void noteTap({required bool receipt}) {
    if (receipt) {
      _pending = _PendingTap.receipt;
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

    if (pending == _PendingTap.receipt) {
      await _share();
    } else {
      final ok = await _askConfirm();
      if (ok == true) await _share();
    }
  }

  static Future<bool> _waitForUi() async {
    for (var i = 0; i < 50; i++) {
      if (Get.context != null && Get.currentRoute != AppRoutes.splash) return true;
      await Future.delayed(const Duration(milliseconds: 300));
    }
    return false;
  }

  static Future<bool?> _askConfirm() {
    return AppDialog.show<bool>(
      GlassAlertDialog(
        title: Text('location_share_dialog_title'.tr),
        content: Text('location_share_dialog_body'.tr),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('common_cancel'.tr),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('location_share_send'.tr),
          ),
        ],
      ),
    );
  }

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
        AppSnackbar.message('location_share_no_location'.tr);
        return;
      }

      final guardians =
          await LocationShareRemoteDatasource(deviceToken).send(deviceId, location);
      AppSnackbar.message(guardians > 0
          ? 'location_share_sent'.tr
          : 'location_share_no_guardian'.tr);
    } catch (e) {
      debugPrint('[LocationShare] 전송 실패: $e');
      AppSnackbar.message('location_share_failed'.tr);
    } finally {
      _busy = false;
    }
  }
}

enum _PendingTap { none, receipt, ask }
