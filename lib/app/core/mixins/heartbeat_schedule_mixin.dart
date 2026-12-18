import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/heartbeat_service.dart';
import 'package:anbucheck/app/core/services/heartbeat_worker_service.dart';
import 'package:anbucheck/app/core/services/local_alarm_service.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/data/datasources/local/token_local_datasource.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/data/datasources/remote/device_remote_datasource.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/utils/no_receiver_store.dart';

/// Heartbeat 시각 변경 기능 Mixin
/// 대상자/보호자 컨트롤러에서 공통으로 사용
mixin HeartbeatScheduleMixin on GetxController {
  /// 예약 시각으로 고를 수 있는 시(hour) 범위. **서버와 반드시 같은 값**
  /// (anbucheck-server/config.py 의 HEARTBEAT_HOUR_MIN/MAX).
  ///
  /// ⚠️ 상한 21시는 UI 취향이 아니라 **서버의 구조적 제약**이다. 서버 미수신 체크
  /// (services/scheduler.py)는 발화 시각을 "그날 로컬 자정 + (예약시각 + 2h)"로
  /// 계산해 매 분 now()와 비교하는데, "그날"이 매 tick마다 now()에서 다시 파생되므로
  /// 22시 이상이면 우변이 항상 미래가 되어 **등호가 영원히 성립하지 않는다.**
  /// 그 대상자는 미수신 판정 자체가 실행되지 않아 안전망 푸시(subject_safety_net)도,
  /// 보호자 caution→warning→urgent 에스컬레이션도 전부 사라진다 — 조용히.
  ///
  /// ⚠️ **하한은 의도적으로 0이다(제한 없음). "새벽은 걸음수가 0이라 오탐"이라는
  /// 이유로 다시 올리지 말 것** — steps_delta가 "오늘 자정~현재" 누적이라, 밤에
  /// 일하고 아침에 잠드는 사람에게는 00:00~07:00이 곧 자기 활동 시간이다.
  /// 그들에게 06:00~08:00은 주간 생활자의 18:00과 같은 자리다.
  ///
  /// 이 가드는 UX용이고 **진짜 방어선은 서버**다(구버전 앱이 계속 PATCH할 수 있으므로).
  static const heartbeatHourMin = 0;

  /// 허용되는 마지막 **시(hour)**. 분은 제한하지 않으므로 실제 선택 가능한 마지막
  /// 시각은 21:59다.
  static const heartbeatHourMax = 21;

  /// 사용자 안내용 경계 표기 — "이 시각 **이전**까지 가능"이라는 배타적 상한이다.
  /// 21:30도 실제로 선택 가능하므로 "오후 9:00까지"로 안내하면 거짓이 된다.
  /// 22:00으로 표기해야 허용 구간(00:00~21:59)과 정확히 일치한다.
  String get heartbeatLimitLabel => formatTimeOfDay(heartbeatHourMax + 1, 0);

  /// 표시 전용 문자열 — 로케일 표기로 포맷된 값이다.
  /// **이 값을 다시 파싱해 시·분을 얻지 말 것.** 시·분은 아래 두 Rx가 정답이다.
  late final heartbeatTime = formatTimeOfDay(18, 0).obs;

  /// 시·분의 단일 진실 소스. `applySchedule`이 모든 경로에서 함께 갱신한다.
  final heartbeatHour = 18.obs;
  final heartbeatMinute = 0.obs;

  /// 보호자에게 걸음수를 보여 주는가(서버 users.share_steps). **null = 아직 모름**(업데이트 직후 등) —
  /// 시각 설정 창은 null이면 서버에서 읽어 온 뒤에 스위치를 그린다(모르는 값을 기본값으로 보여 주지 않는다).
  final shareSteps = RxnBool();

  /// 스위치 저장 중 — 연타로 요청이 엇갈리지 않게 그동안 스위치를 잠근다.
  final shareStepsSaving = false.obs;

  /// 로컬 저장된 스케줄 로드 (onInit / onResumed에서 호출)
  /// iOS 백그라운드 복귀 시 SharedPreferences 캐시가 디스크와 불일치할 수 있으므로
  /// reload() 후 읽기
  Future<void> loadScheduleFromLocal() async {
    await getReloadedPrefs();
    final (h, m) = await TokenLocalDatasource().getHeartbeatSchedule();
    applySchedule(h, m);
    shareSteps.value = await TokenLocalDatasource().getShareSteps();
  }

  /// `GET /devices/me` 응답의 share_steps를 반영(+로컬 캐시). 필드가 없으면(구버전 서버) 그대로 둔다.
  Future<void> applyShareStepsFromDevice(Map<String, dynamic> data) async {
    final v = data['share_steps'];
    if (v is! bool) return;
    shareSteps.value = v;
    await TokenLocalDatasource().saveShareSteps(v);
  }

  /// 시각 설정 창을 열 때 공개 여부를 아직 모르면 서버에서 읽어 온다(실패하면 스위치 대신 진행 표시 유지).
  Future<void> _ensureShareStepsLoaded() async {
    if (shareSteps.value != null) return;
    try {
      final token = await TokenLocalDatasource().getDeviceToken();
      if (token == null) return;
      await applyShareStepsFromDevice(await DeviceRemoteDatasource().getMyDevice(token));
    } catch (e) {
      debugPrint('[share-steps] 공개 여부 조회 실패: $e');
    }
  }

  /// 스위치 변경 — 시각 확인/취소와 **무관하게 즉시** 서버에 저장한다.
  ///
  /// ⚠️ 표시만 바꾸는 설정이다. 여기서 예약 재설정·`lastScheduledKey` 초기화·heartbeat 전송을
  /// 하지 말 것(`onHeartbeatTimeChanged`를 거치지 않는 이유). 실패하면 이전 값으로 되돌린다.
  Future<void> setShareSteps(bool value) async {
    if (shareStepsSaving.value || shareSteps.value == value) return;
    final prev = shareSteps.value;
    shareSteps.value = value;
    shareStepsSaving.value = true;
    try {
      final token = await TokenLocalDatasource().getDeviceToken();
      if (token == null) throw Exception('device token 없음');
      await DeviceRemoteDatasource().updateShareSteps(token, value);
      await TokenLocalDatasource().saveShareSteps(value);
    } catch (e) {
      debugPrint('[share-steps] 저장 실패: $e');
      shareSteps.value = prev;
      AppSnackbar.show('', 'share_steps_failed'.tr, duration: const Duration(seconds: 2));
    } finally {
      shareStepsSaving.value = false;
    }
  }

  /// 시각 값을 UI에 반영 (API 호출 없이 표시만 갱신)
  void applySchedule(int hour, int minute) {
    heartbeatHour.value = hour;
    heartbeatMinute.value = minute;
    _applyToHeartbeatTime(hour, minute);
  }

  Future<void> showTimePickerDialog() async {
    // 기다리지 않는다 — 창은 바로 열고, 값이 오면 스위치 자리가 진행 표시에서 스위치로 바뀐다.
    _ensureShareStepsLoaded();
    if (Platform.isIOS) {
      await _showCupertinoTimePicker();
    } else {
      await _showMaterialTimePicker();
    }
  }

  /// 피커 초기값 — 표시 문자열을 되파싱하지 않고 int Rx를 그대로 읽는다.
  /// (되파싱은 로케일마다 표기가 달라지는 순간 반드시 깨진다)
  ///
  /// 시(hour)는 허용 범위로 clamp한다 — 구버전 앱에서 22시 이상을 저장해 둔 기기가
  /// 있을 수 있고, iOS `CupertinoDatePicker`는 `initialDateTime`이 `maximumDate`를
  /// 넘으면 **assert로 죽는다**(date_picker.dart의 initialDateTime 단언).
  (int hour, int minute) _currentTime() => (
        heartbeatHour.value.clamp(heartbeatHourMin, heartbeatHourMax),
        heartbeatMinute.value,
      );

  Future<void> _showMaterialTimePicker() async {
    final (hour, minute) = _currentTime();
    final picked = await showGlassTimePicker(
      initialTime: TimeOfDay(hour: hour, minute: minute),
      // Material `showTimePicker`에는 선택 범위를 제한하는 파라미터가 없다(입력 모드의
      // 검증자도 private이라 주입 불가). 그래서 다이얼에서는 22시 이후도 고를 수 있고,
      // 실제 차단은 _updateTime의 사후 가드가 한다. 대신 헤더 문구로 **고르기 전에**
      // 상한을 알려 거절당하는 경험 자체를 줄인다.
      helpText: 'heartbeat_picker_help'.trParams({'limit': heartbeatLimitLabel}),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx)
            .copyWith(alwaysUse24HourFormat: timeStyle == TimeStyle.h24),
        // 시각 선택 다이얼로그 바로 아래에 걸음수 공개 카드를 붙인다. Material 시각 선택기에는
        // 위젯을 끼울 자리가 없어 다이얼로그 밖에 같은 모양의 카드로 둔다. 가로 화면처럼 세로가
        // 모자라면 둘이 함께 스크롤된다(다이얼로그 크기는 시각 선택기가 스스로 정한다).
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                child!,
                Padding(
                  // TimePickerDialog의 기본 바깥 여백(가로 40)과 맞춰 폭을 다이얼로그와 비슷하게
                  padding: const EdgeInsets.fromLTRB(40, 0, 40, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: _ShareStepsTile(controller: this, cupertino: false),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null) await _updateTime(picked.hour, picked.minute);
  }

  Future<void> _showCupertinoTimePicker() async {
    final (hour, minute) = _currentTime();
    final initialDate = DateTime(2026, 1, 1, hour, minute);
    var selectedTime = initialDate;

    await showGlassSheet<void>(
      // 높이를 고정하지 않는다 — 아래 걸음수 공개 구역의 설명이 언어마다 1~3줄로 달라서다.
      // 휠은 SizedBox로 높이를 고정해 예전(전체 336) 크기를 유지한다.
      // 아래 안전 영역 여백은 GlassSheet가 이미 넣는다.
      builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  child: Text('common_cancel'.tr),
                  onPressed: () => Navigator.pop(context),
                ),
                CupertinoButton(
                  child: Text('common_confirm'.tr),
                  onPressed: () async {
                    Navigator.pop(context);
                    await _updateTime(selectedTime.hour, selectedTime.minute);
                  },
                ),
              ],
            ),
            // CupertinoDatePicker 자체에는 제목/안내 영역이 없다(Material의 helpText에
            // 해당하는 파라미터가 없음). 이 모달을 직접 조립하고 있으므로 여기에 넣는다.
            // iOS는 범위 밖 시각이 회색으로 보이기만 해서 **왜** 못 고르는지 알 수 없다.
            // 이 한 줄이 그 이유를 설명한다 — Android보다 오히려 더 필요하다.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'heartbeat_picker_help'.trParams({'limit': heartbeatLimitLabel}),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
            ),
            SizedBox(
              height: 230,
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: timeStyle == TimeStyle.h24,
                initialDateTime: initialDate,
                // `.time` 모드에서도 maximumDate가 동작한다 — 단 initialDateTime과
                // **같은 날짜**여야 한다(같은 날이 아니면 시각 제한이 걸리지 않는다).
                // 범위 밖 항목은 회색으로 표시되고, 스크롤이 거기 멈추면 자동으로
                // 되돌아오며, onDateTimeChanged 자체가 호출되지 않는다.
                // 하한은 두지 않으므로 minimumDate는 지정하지 않는다.
                maximumDate: DateTime(
                  initialDate.year,
                  initialDate.month,
                  initialDate.day,
                  heartbeatHourMax,
                  59,
                ),
                onDateTimeChanged: (dateTime) {
                  selectedTime = dateTime;
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: _ShareStepsTile(controller: this, cupertino: true),
            ),
          ],
        ),
    );
  }

  void _applyToHeartbeatTime(int hour, int minute) {
    heartbeatTime.value = formatTimeOfDay(hour, minute);
  }

  Future<void> _updateTime(int hour, int minute) async {
    // 두 피커(Material/Cupertino) 모두 시간대 자체를 제한할 수 없어(time 모드에서는
    // min/max가 먹지 않는다) 선택 후 여기서 거른다. 두 경로가 모두 이 메서드를
    // 통과하므로 여기가 단일 관문이다.
    if (hour < heartbeatHourMin || hour > heartbeatHourMax) {
      AppSnackbar.show(
        'heartbeat_range_limit_title'.tr,
        'heartbeat_range_limit_message'.trParams({'limit': heartbeatLimitLabel}),
      );
      return;
    }
    await onHeartbeatTimeChanged(hour, minute);
  }

  /// 시각 변경 후 서버 전송 → 성공 시 로컬 저장 + 예약 트리거(WorkManager/로컬알림) 재설정.
  ///
  /// 시각 변경의 source of truth는 **서버 저장 + 로컬 저장**이다. 그게 성공하면
  /// 사용자에겐 성공으로 보고한다(예약 재설정/즉시 전송 실패는 best-effort — 로깅만).
  ///
  /// **예약 트리거 정책** (`forceNextDay = 이미오늘전송됨 || 새시각이오늘지남`):
  ///   1) **이미 오늘 전송됨** → 오늘 할 일은 끝 → 모든 트리거 내일로(forceNextDay).
  ///      `lastHeartbeatDate`를 유지해 오늘 재전송을 막는다(다음 사이클 = 내일).
  ///   2) **미전송 + 새 시각이 오늘 이미 지남(과거)** → 사용자가 앱에서 시각을 바꾼 것
  ///      자체가 살아있음 증거이므로 **지금 즉시 heartbeat 전송**(오늘분 기록 → 거짓
  ///      미수신 경고 방지). 안전망 알람은 내일로(forceNextDay) — 변경 직후 오늘
  ///      즉시 발화하던 스퓨리어스 알림 차단. 전송 성공 시 `_onHeartbeatSent`가
  ///      worker/알람을 내일로 재확정(멱등). 전송 실패해도 안전망은 이미 내일 예약됨.
  ///   3) **미전송 + 새 시각이 미래** → 그 시각에 트리거 예약(오늘). Android 안전망
  ///      알람은 설계대로 heartbeat+3h, iOS는 정시.
  Future<void> onHeartbeatTimeChanged(int hour, int minute) async {
    final tokenDs = TokenLocalDatasource();

    // 1) 핵심 — 서버 전송 + 로컬 저장. 여기 실패만 진짜 실패.
    final bool wasReportedToday;
    try {
      final deviceToken = await tokenDs.getDeviceToken();
      final deviceId = await tokenDs.getDeviceId();
      if (deviceToken == null || deviceId == null) return;

      // 시각 변경 시점의 "오늘 이미 전송됨" 여부 — 키 클리어 전에 캡처해야 정확.
      // 다른 읽기 지점(loadStatus/_reloadHeartbeatState)과 동일하게 prefs를 reload한 뒤
      // 읽는다 — 첫 전송 직후 등 SharedPreferences 인메모리 캐시가 디스크와 불일치할 때
      // stale(빈) 값을 읽어 wasReportedToday=false로 오판하던 것을 방지.
      await getReloadedPrefs();
      final lastDate = await tokenDs.getLastHeartbeatDate() ?? '';
      wasReportedToday =
          lastDate.isNotEmpty && lastDate == formatYmd(DateTime.now());

      await DeviceRemoteDatasource().updateHeartbeatSchedule(deviceToken, deviceId, hour, minute);
      await tokenDs.saveHeartbeatSchedule(hour, minute);
      heartbeatHour.value = hour;
      heartbeatMinute.value = minute;
      _applyToHeartbeatTime(hour, minute);

      if (!wasReportedToday) {
        // 미전송이면 **선점 키만** 비워 새 시각에 전송이 가능하게 한다.
        //
        // ⚠️ `lastHeartbeatDate`/`lastHeartbeatTime`은 **여기서 절대 비우지 말 것**
        // (2026-04-03부터 있던 결함을 2026-08-30에 제거).
        // 빈 `last_heartbeat_date`는 두 컨트롤러의 `_checkAndSendHeartbeat`가
        // **"첫 설치"로 읽는 신호**(`hasEverSent`)다. 여기서 비우면 시각 변경이
        // 신규 설치를 사칭하게 되어, 다음 앱 진입에서 `isScheduleInFuture` 가드가
        // 통째로 우회되고 **새 예약시각 전에 안부가 나간다.** 그러면 그날 정시
        // 전송이 스킵되어 걸음수가 앱을 연 시각까지만 기록된다 — 이 파일 위쪽
        // 케이스 3("미전송 + 새 시각이 미래 → 그 시각에 트리거 예약")을 정면으로
        // 위반한다. (2026-08-30 실측: 21:00으로 바꾼 뒤 17:59에 전송돼 7,091보로 고정)
        //
        // 날짜를 남겨도 이 분기는 정의상 `lastDate != 오늘`이라 `isReportedToday`는
        // 그대로 false다 — 새 시각 전송을 실제로 막는 것은 `lastScheduledKey`뿐이다.
        // 또한 worker 콜백(`heartbeat_worker_service.dart`)의 회복 전송 분기가
        // `lastDate.isNotEmpty`를 요구하므로, 날짜가 살아 있어야 그 경로도 동작한다.
        await tokenDs.saveLastScheduledKey('');
      }
      // 이미 전송됨이면 lastHeartbeatDate를 유지 → 오늘 재전송 안 함, 다음 사이클은 내일.
    } catch (e, st) {
      debugPrint('[heartbeat-time] 시각 변경 실패(서버/로컬 저장): $e\n$st');
      AppSnackbar.show(
        'heartbeat_change_failed_title'.tr,
        'heartbeat_change_failed_message'.tr,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    final now = DateTime.now();
    final newTimeToday = DateTime(now.year, now.month, now.day, hour, minute);
    final passedToday = !newTimeToday.isAfter(now);

    // 2) 예약 트리거 재설정 — best-effort. 실패해도 시각 변경 자체는 성공.
    // Android: WorkManager / iOS G+S: 로컬 알림(BGTask 미사용, 오늘/내일은 schedule이 자동 결정)
    try {
      if (Platform.isAndroid) {
        await HeartbeatWorkerService.schedule(hour, minute);
      }
      await LocalAlarmService.schedule(hour, minute);
    } catch (e, st) {
      debugPrint('[heartbeat-time] 예약 트리거 재설정 실패(무시 — 시각 변경은 성공): $e\n$st');
    }

    // 3) 미전송 + 과거 시각 → 지금 즉시 전송(오늘분 기록 → 거짓 미수신 경고 방지).
    //    execute()는 _busy + SQLite 락 + lastScheduledKey로 자가 직렬화돼 중복 전송이
    //    구조적으로 차단되므로 역할(S/G+S) 무관하게 직접 호출해도 안전하다.
    //    성공 시 _onHeartbeatSent가 worker/알람을 내일로 재확정(위 forceNextDay와 동일).
    if (!wasReportedToday && passedToday) {
      try {
        await HeartbeatService()
            .execute(manual: false, isInteractiveAtTrigger: true);
        // 전송 성공 시 lastHeartbeatDate가 오늘로 저장된다 → 사용자에게 "안부 전송됨"을
        // 안내(기존 다국어 키 재사용: "보호자에게 안부를 전했습니다."). 네트워크 실패 시엔
        // 보류 큐로 들어가 날짜가 갱신되지 않으므로 아래 시각 변경 메시지로 폴백.
        final after = await tokenDs.getLastHeartbeatDate() ?? '';
        if (after == formatYmd(DateTime.now())) {
          // 받을 사람이 없으면 전했다고 하지 않는다(서버 응답 `no_receiver`) — "오늘의 안부를 기록했습니다".
          AppSnackbar.show(
              '',
              await NoReceiverStore.get()
                  ? 'nse_no_receiver_title'.tr
                  : 'subject_home_manual_report_sent'.tr);
          return;
        }
      } catch (e, st) {
        debugPrint('[heartbeat-time] 변경 직후 즉시 전송 실패(무시): $e\n$st');
      }
    }

    final message = 'heartbeat_scheduled_today'.trParams({'time': heartbeatTime.value});
    AppSnackbar.show('', message);
  }
}


/// 시각 설정 창 안의 "보호자에게 걸음수 보여주기" 구역 — 아이콘 · 제목/설명 · 스위치.
///
/// 설명은 현재 상태에 맞춰 바뀐다(켜짐: 보호자가 보는 것 / 꺼짐: 걸음수 대신 활동량만).
/// 번역이 긴 언어를 위해 설명은 줄 수 제한 없이 감싸고, 스위치는 제목 줄 높이에 맞춘다.
/// 공개 여부를 아직 모르면(null) 스위치 대신 작은 진행 표시를 그린다.
class _ShareStepsTile extends StatelessWidget {
  final HeartbeatScheduleMixin controller;
  final bool cupertino;

  const _ShareStepsTile({required this.controller, required this.cupertino});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Obx(() {
      final value = controller.shareSteps.value;
      final saving = controller.shareStepsSaving.value;
      final title = Text(
        'share_steps_title'.tr,
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GlassColors.title),
      );
      final desc = Text(
        value == false ? 'share_steps_desc_off'.tr : 'share_steps_desc_on'.tr,
        style: TextStyle(fontSize: 13, height: 1.35, color: GlassColors.body),
      );
      final Widget trailing;
      if (value == null) {
        trailing = SizedBox(
          width: 51,
          child: Center(
            child: cupertino
                ? const CupertinoActivityIndicator()
                : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        );
      } else {
        final onChanged = saving ? null : controller.setShareSteps;
        trailing = cupertino
            ? CupertinoSwitch(value: value, activeTrackColor: primary, onChanged: onChanged)
            : Switch(value: value, onChanged: onChanged);
      }

      final content = Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(Icons.directions_walk_rounded, size: 22, color: primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 3), desc],
                ),
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      );

      // iOS 시트: 시트 배경 위에 한 톤 진한 면(구분선 없이 톤으로 나눈다).
      if (cupertino) {
        return DecoratedBox(
          decoration: BoxDecoration(
            color: CupertinoColors.tertiarySystemFill.resolveFrom(context),
            borderRadius: BorderRadius.circular(14),
          ),
          child: content,
        );
      }
      // Android: 시각 선택 다이얼로그와 같은 면색·큰 모서리·글래스 테두리의 카드.
      final theme = Theme.of(context);
      return Material(
        color: theme.timePickerTheme.backgroundColor ?? theme.colorScheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: GlassColors.border, width: GlassColors.borderWidth),
        ),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4), child: content),
      );
    });
  }
}
