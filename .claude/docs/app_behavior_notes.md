# 앱 동작 상세 — G+S·구독 게이팅·알림 트레이·위치

> CLAUDE.md에서 옮긴 원문(2026-11-30). 요약과 되돌리지 말 것 규칙은 CLAUDE.md에 있다.
> 더 자세한 근거는 `PRD-FrontEnd.md` §9.7(G+S)·§9.8(구독)·§2.5.2(트레이).

## G+S (Guardian+Subject) 모드

보호자가 동시에 대상자 역할을 겸하는 모드. 두 가지 진입 경로:

1. **설정에서 활성화**: 보호자 설정 화면 → G+S 토글 → `enableSubjectFeature()` → invite_code 발급 + heartbeat 예약
2. **재설치 시 자동 감지**: 스플래시 `FirstRunEntry.start()` → `checkDevice(deviceId)` → `has_invite_code: true` → 권한 화면에 `isAlsoSubject: true` 전달

**핵심 플래그:**
- `TokenLocalDatasource.isAlsoSubject` — G+S 활성화 여부 (로컬)
- `PermissionController.needsActivityPermission` — `Platform.isAndroid && (isSubjectMode || isAlsoSubject)`
- `GuardianDashboardController._scheduleHeartbeatIfGS()` — G+S일 때만 onInit에서 서버 스케줄 재동기화 + Android는 WorkManager 재등록, **iOS는 `LocalAlarmService.schedule()` 재단언** (idempotent — `matchDateTimeComponents.time`으로 한 번 등록하면 OS가 매일 자동 반복하므로 중복 등록은 동일 ID 덮어쓰기로 안전. 재설치 시 prefs는 복원되지만 알람은 사라지므로 onInit 재단언이 필수)

**G+S 관련 컨트롤러:**
- `GuardianDashboardController` — G+S 라이프사이클 + heartbeat 자동 재전송 단독 소유: 활성화/비활성화, WorkManager/LocalAlarm 예약, `_checkAndSendHeartbeat` 미전송 체크, 안전코드 페이지 진입. **진입점 2원화**: (1) onInit/onResumed → `refreshAndSend()` → `_checkAndSendHeartbeat()` → `isReportedToday=false`일 때만 전송(`manual:false`), (2) FcmService `gs_deadman` 탭 → `refreshAndForceSend()` → `isReportedToday=false`일 때만 전송(`manual:true`), 이미 전송됐으면 전송 없이 다이얼로그만 표시(Android `subject_safety_net` 탭과 동일 패턴). `priorTime`은 탭 직전 `_captureHeartbeatStateForSafetyNet()`이 미리 캡처하므로 전송 스킵 시에도 "이미 @priorTime에 전달됨" 다이얼로그가 정확히 안내됨. Dashboard/Settings 바인딩에서 `permanent: true`로 공유 등록하여 SafetyCode에서도 `Get.find` 가능
- `GuardianSafetyCodeController` — UI 전용 (invite_code, heartbeat 스케줄 변경, 수동 보고, 긴급 요청). 보고 상태 표시는 Dashboard의 `lastHeartbeatDate`/`lastHeartbeatTime`/`isReportedToday` Rx를 구독. 수동 보고(`reportNow`) 후 `_dashboard.reloadHeartbeatState()` 호출해 카드 즉시 갱신. 긴급 요청(`sendEmergency`)은 S 홈과 동일하게 공통 헬퍼 `captureEmergencyLocation()`로 위치 획득 후 `EmergencyRemoteDatasource.send(deviceId, location: ...)` — G+S 사용자도 긴급 시 위치가 첨부됨. `locationPermissionDenied` Rx + `requestLocationPermissionAgain()`으로 긴급 버튼 아래 권한 경고 위젯 동작
- `GuardianSettingsController` — UI 전용. G+S 활성화/해제/탈퇴 시 Dashboard 컨트롤러에 위임
- `FirstRunEntry`(`core/services/first_run_entry.dart`, 2026-12-18 모드 선택 화면 대체) — 재설치 시 `has_invite_code`로 G+S 감지 → `isAlsoSubject` 전달. 새 사용자는 보호자로 보낸다
- [안전 코드 삭제](코드 카드 안) → `confirmDeleteSafetyCode()`(해당 줄만 보이는 확인 창) → `disableSubjectFeature()`. 성공 시 화면은 `Get.key.currentState?.pop()`으로 닫는다 — `Get.back()`은 완료 스낵바만 닫고 화면을 남긴다(GetX 4)

## 구독 게이팅 (보호자 모니터링 잠금)

구독 만료/체험 종료 시 **보호자 모니터링의 "시각화"만 마스킹한다**(통신 차단 아님). 상세는 PRD-FrontEnd §9.8.

- **`SubscriptionService`** (`core/services/subscription_service.dart`, Splash `permanent`, 영속값 init) — `subscription_active` 단일 반응형 소스(`RxBool isActive`). `subscription_active`를 쓰는 모든 경로(IAP verify, `/subjects`·`/devices/me` 응답)가 `set()`으로 일원화(Rx+영속 동시).
- **마스킹 위치(표시 전용)**: `/subjects`는 정상 호출(연결관리와 공유 — 통신 막아봐야 옆 탭에서 받아오므로 실효 없음)하고, **대시보드 `_mapSubjects`에서 표시값만 치환** — 만료 시 `alertLevel→'normal'`(등급 변화 숨김)·`weeklySteps→[0×7]`·`daysInactive→0`·마지막 확인 숨김·걸음수 비공개 카드는 "수집 중" 발자국 정지 그림·활동량 문구는 "활동량"만(2026-12-03), 이름/배터리는 실제값. 30일 차트(`loadMonthlyStepsIfNeeded`)도 만료면 서버 호출 없이 `[0×30]`. 알림은 `load`에서 `!isActive`면 비움(빈 상태). 대시보드 상단 **만료 안내 카드**가 구독 동선([설정으로 이동]) 제공.
- **즉시 해제**: 대시보드(permanent) `ever(isActive)` true → `monthlyStepsCache.clear()` + `_loadSubjects(force)` 재매핑(캐시 실제값 즉시). 알림(lazyPut)은 탭 진입 `onInit→load` 또는 살아있으면 `ever`로 fresh. 결제는 설정(비게이트)→IAP→`/verify`(비게이트)로 항상 가능.
- **절대 건드리지 않음**: heartbeat 전송 경로(`_checkAndSendHeartbeat`/`_scheduleHeartbeatIfGS`)와 `safety_home`(guardianCount 게이팅)에는 앱 쪽 read-gate 없음 — 예약·전송은 구독 무관 계속 동작. 2026-12-18부터 **받을 사람이 없으면**(구독 중인 보호자 없음 + 나를 위한 안부 미이용) 서버가 `no_receiver: true`로 응답한다(앱은 성공 처리, Android는 알림 없음·iOS는 "오늘의 안부를 기록했습니다", PRD §9.8.1). safety_home은 `set` 쓰기만 경유.
- ⚠️ **거짓 안심 / emergency 불일치(의도)**: 만료 중 대시보드는 실제 긴급/경고 대상자도 '정상'으로 표시(거짓 안심) + **서버도 만료 보호자에게는 SOS(긴급 도움 요청)를 포함한 보호자 Push를 전부 보내지 않는다**(`_get_active_guardians`가 구독 활성 보호자만 반환, 긴급 경로 `emergency_service.py`도 같은 함수 사용) + 알림 목록도 차단. 의도된 제품 결정(2026-11-07 확정) — SOS만 예외로 보내도록 "수정"하지 말 것. 대상자 본인 `subject_safety_net`은 구독 무관.
- ~~**무료체험 종료 1회 로컬 알림**~~ — **2026-12-18 폐지, 서버 푸시(`trial_ending` 7일·1일 전)로 이관 — 체험이 끝난 날에는 알리지 않는다(당일 `subscription_expired`는 유료 구독만). 스플래시가 남은 예약을 지운다.** 옛 설명: (`LocalAlarmService.scheduleTrialEnded`, ID `_trialEndedId`, payload `trial_ended`): **최초 설치 보호자 전용**. onboarding `_saveAndNavigate`에서 register 직전 `checkDevice.exists==false`(첫 설치)면 가입 +90일(서버 `FREE_TRIAL_DAYS=90`과 동일, 로컬 계산)에 단발 예약(`matchDateTimeComponents` 없음, 재부팅은 `ScheduledNotificationBootReceiver`로 복원). 제목 "안부"/"Anbu", 본문 `trial_ended_noti_body`(20개 언어). 탭 → 보호자 설정(구독). **취소**: IAP verify 성공(유료 전환)·탈퇴(`deleteAccount`)에서 `cancelTrialEnded()`. 재설치·S→G+S 전환은 예약 안 함(서버 RTDN이 없는 서버 시간 기반 체험이라 푸시 대신 클라 로컬 알림으로 처리).
## 알림 트레이 정리 (보호자 알림 탭 시에만)

> 상세는 PRD-FrontEnd §2.5.2.

**2026-12-11 사용자 결정 — 알림 목록 페이지에서 볼 수 있는 알림만, 그 알림을 탭해 목록으로 들어갈 때만 지운다.** 목록에서 전부 보게 되니 그때만 트레이를 비운다. 앱 아이콘·전달 완료 알림 본문·[📍 위치 전달하기] 버튼으로 열 때는 아무것도 지우지 않는다(iOS 배지만 0). 대상: 서버 보호자 알림(걸음수·활동량·미전송 경고·긴급·위치 등) — Android 태그 `anbu_subject_<대상자 id>`, iOS type 허용목록(`FcmService._guardianListTapTypes`와 AppDelegate `listTypes`가 같아야 한다). **언제나 남는 것**: 전달 영수증(위치 버튼), **내 안부 미전송 알림**(Android 칸은 전송 성공 경로 `cancelSubjectSafetyNet`이 지운다), 구독 알림(`anbu_subject_default`, 목록에 없다). 이전 "포그라운드 진입마다 전부 지우기"는 폐기 — 보호자 알림·내 미전송 안내가 위치 버튼 한 번에 사라졌다.

- 진입점: 보호자 알림 탭으로 **알림 목록에 들어가기로 정해졌을 때만**(`FcmService.shouldOpenNotificationList`가 true, 2026-12-30) — 어제 알림 탭으로 대시보드에 머물면 지우지 않는다. 예외로 `getNotificationAppLaunchDetails`(앱이 앞에 있을 때 띄운 보호자 알림) 캐시 지점은 `_clearTrayIfGuardianTap`으로 바로 지운다. `FcmService.init()` 말미와 `AppLifecycleListener(onResume:)`도 부르지만 `guardianTap: false`라 iOS 배지만 0으로 둔다.
- 구현: `LocalAlarmService.clearDeliveredNotifications(guardianTap:)` → Android는 `screen_state` 채널의 `clearDeliveredNotifications`(`activeNotifications`에서 태그 `anbu_subject_*`(단 `anbu_subject_default` 제외)만 `cancel`, posted 전용), iOS는 AppDelegate `kr.co.anbucheck/notifications` 채널의 `clearDelivered`(`guardianTap`일 때만 `getDeliveredNotifications`에서 영수증이 아니고 type이 목록 알림인 것만 `removeDeliveredNotifications`, 언제나 배지 0). screen_state는 Android 전용 플러그인이라 iOS는 AppDelegate `didInitializeImplicitFlutterEngine`에서 `applicationRegistrar.messenger()`로 채널 등록(`getFlutterVC()`는 scene 기반 앱에서 런치 직후 nil일 수 있음).
- ⚠️ **불변 규칙 — 예약(pending)은 절대 건드리지 말 것**: `FlutterLocalNotificationsPlugin.cancelAll()`(표시+예약 동시 제거)과 iOS `removeAllPendingNotificationRequests` 사용 금지. iOS **오프라인 폴백 알림**(`anbu_offline_<날짜>`)은 pending으로 살아 있어야 **망이 없는 날** 발화한다 — 푸시는 망이 있어야 도착하므로 그 역할을 대신할 수 없고, 지우면 오프라인 사용자에게 알릴 유일한 수단이 사라진다. `trial_ended` 단발 예약도 동일.
- `cancelSubjectSafetyNet()`/`cancelSendFailed()`는 **대체되지 않는다** — WorkManager 백그라운드 isolate(앱 미포그라운드)에서 `_onHeartbeatSent`가 호출하는 별개 경로다.
- **앱이 이미 포그라운드일 때 도착한 알림은 정리 대상이 아니다(의도)**: `_handleForegroundMessage`가 앱이 열린 상태에서도 트레이 알림을 표시하고 iOS `willPresent`도 `.list`를 반환하지만, resume 전환이 없어 다음 백그라운드→포그라운드 사이클까지 남는다. 즉시 제거하면 방금 띄운 헤드업 알림을 사용자가 읽기 전에 지우게 되므로 **현행 유지**로 결정(2026-07-30). 지연 제거·표시 억제로 "수정"하지 말 것.

## 위치 수집 범위

정기 heartbeat에는 위치를 일절 포함하지 않는다. 대상자가 [🚨 도움이 필요해요] 버튼을 누른 경우에 한해 사용자 동의 하에 1회 수집하여 보호자 전원에게 전달하고, 서버는 `notification_events` 테이블에만 저장한다(최대 24시간 보관, 자정 정리 스케줄러가 일괄 삭제). 백그라운드 위치는 절대 사용하지 않는다 (`ACCESS_BACKGROUND_LOCATION` / `Always` / `Background Modes: location` 모두 금지).

