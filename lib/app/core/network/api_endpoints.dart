import 'package:anbucheck/app/core/config/api_config.dart';

class ApiEndpoints {
  ApiEndpoints._();

  /// 로컬 테스트: ApiConfig.baseUrl (http://10.0.2.2:8000)
  /// 프로덕션 배포 후: ApiConfig.baseUrl을 Railway URL로 교체
  static const String baseUrl = ApiConfig.baseUrl;
  static const Duration timeout = Duration(seconds: 30);

  // ────────────────────────────────────────────────
  // [공통] 사용자 등록
  // ────────────────────────────────────────────────

  /// POST /api/v1/users
  /// - 대상자: role="subject" 로 등록 → 서버가 invite_code 발급 (예: "K7M-4PXR")
  /// - 보호자: role="guardian" 으로 등록 → invite_code 없음
  /// 두 역할 모두 device_token을 응답으로 받아 이후 요청에 사용
  static const String users = '/api/v1/users';

  /// DELETE /api/v1/users/me
  /// - 현재 사용자 계정 및 관련 데이터 전체 삭제 (탈퇴)
  static const String usersMe = '/api/v1/users/me';

  /// GET /api/v1/users/check-device?device_id=xxx
  /// - 기존 등록 여부 확인 (순수 조회, 데이터 수정 없음)
  static const String usersCheckDevice = '/api/v1/users/check-device';

  // ────────────────────────────────────────────────
  // [대상자 전용] 안부 확인 Heartbeat
  // ────────────────────────────────────────────────

  /// POST /api/v1/heartbeat
  /// - 대상자 앱이 서버의 FCM Silent Push(heartbeat_trigger)를 수신했을 때 호출
  /// - 센서 스냅샷(배터리, 화면 잠금 여부 등)을 포함하여 안부 신호를 전송
  /// - 서버는 수신 시각을 기록하고 경고 등급을 정상으로 리셋
  /// ※ 보호자 앱에서는 절대 호출하지 않음
  static const String heartbeat = '/api/v1/heartbeat';

  /// POST /api/v1/emergency
  /// - 대상자가 긴급 도움 요청 버튼을 눌렀을 때 호출
  /// - 서버: urgent alert 즉시 생성 + 보호자 전원에게 긴급 Push 발송 (DND 무시)
  /// - 기존 경고 에스컬레이션(caution→warning→urgent)을 거치지 않고 즉시 긴급
  /// ※ 보호자 앱에서는 절대 호출하지 않음
  static const String emergency = '/api/v1/emergency';

  /// POST /api/v1/location-share — 안부 알림 탭으로 현재 위치만 보호자에게 공유(안부 보고 아님)
  static const String locationShare = '/api/v1/location-share';

  // ────────────────────────────────────────────────
  // 나를 위한 안부(셀프케어) — 안부 보고(heartbeat)와 별개 경로
  // ────────────────────────────────────────────────

  /// GET 조회 · PUT 등록/수정 · DELETE 그만두기(저장한 내용 즉시 삭제).
  /// 404면 서버가 아직 지원하지 않는 것 — 앱은 들어가는 곳을 모두 숨긴다.
  static const String selfCare = '/api/v1/self-care';
  static const String selfCareVerifyEmail = '/api/v1/self-care/verify-email';
  static const String selfCareVerifyEmailConfirm = '/api/v1/self-care/verify-email/confirm';
  static const String selfCareCheckEmail = '/api/v1/self-care/check-email';
  static const String selfCarePause = '/api/v1/self-care/pause';
  static const String selfCareResume = '/api/v1/self-care/resume';
  static const String selfCareConfirm = '/api/v1/self-care/confirm';
  static const String selfCareMessage = '/api/v1/self-care/message';
  static const String selfCareTestEmail = '/api/v1/self-care/test-email';
  static const String selfCarePreview = '/api/v1/self-care/preview';

  // ────────────────────────────────────────────────
  // [보호자 전용] 대상자 연결 관리
  // ────────────────────────────────────────────────

  /// POST /api/v1/subjects/link  { invite_code: "K7M-4PXR" }
  /// - 보호자가 대상자의 invite_code를 입력하여 연결 요청
  /// - 성공 시 guardians 테이블에 (subject_user_id, guardian_user_id) 매핑 생성
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String subjectsLink = '/api/v1/subjects/link';

  /// GET /api/v1/subjects
  /// - 보호자가 연결된 대상자 목록 및 각 대상자의 최신 heartbeat 상태 조회
  /// - 반환값: 대상자별 마지막 heartbeat 시각, 경고 등급(정상/주의/경고/긴급) 포함
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String subjects = '/api/v1/subjects';

  /// PUT /api/v1/subjects/aliases  { aliases: { "K7M-4PXR": "삼촌" } }
  /// - 보호자가 붙인 대상자 별칭을 서버에 동기화 (Push 본문에 "누구의 알림인지" 표시용)
  /// - 개별 저장(1개짜리 맵)과 앱 업데이트 후 백필(맵 전체)이 같은 경로를 씀 → 멱등
  /// - 실패해도 Push는 기존 정형 문구로 나가므로 앱 기능에 영향 없음 (fire-and-forget)
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String subjectAliases = '/api/v1/subjects/aliases';

  /// DELETE /api/v1/subjects/{guardianId}/unlink
  /// - 보호자가 특정 대상자와의 연결을 해제
  /// - guardianId: 보호자 본인의 user_id (경로 파라미터)
  /// ※ 대상자 앱에서는 호출하지 않음
  static String subjectUnlink(int guardianId) =>
      '/api/v1/subjects/$guardianId/unlink';

  /// GET /api/v1/subjects/{subjectUserId}/step-history?days={N}
  /// - 보호자가 특정 대상자의 N일 걸음수 이력 조회
  /// - 7 ≤ days ≤ 30 (서버가 클램프)
  static String subjectStepHistory(int subjectUserId, int days) =>
      '/api/v1/subjects/$subjectUserId/step-history?days=$days';

  // ────────────────────────────────────────────────
  // [보호자 전용] 구독 (인앱 결제)
  // ────────────────────────────────────────────────

  /// POST /api/v1/subscription
  /// - 보호자가 연간 구독(anbu_yearly, $9.99/년) 결제 영수증을 서버에 등록
  /// - 3개월 무료 체험 → 이후 유료 전환 시 호출
  /// ※ 대상자 앱은 완전 무료 — 구독 API 사용 없음
  static const String subscription = '/api/v1/subscription';

  /// POST /api/v1/subscription/verify
  /// - 앱 실행 시 보호자의 구독 유효성을 검증 (Apple/Google 영수증 재확인)
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String subscriptionVerify = '/api/v1/subscription/verify';

  /// POST /api/v1/subscription/restore
  /// - 보호자가 기기 변경 또는 재설치 후 기존 구독을 복원
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String subscriptionRestore = '/api/v1/subscription/restore';

  // ────────────────────────────────────────────────
  // [보호자 전용] 경고 알림 관리
  // ────────────────────────────────────────────────

  /// GET /api/v1/alerts
  /// - 보호자가 수신한 경고 알림 목록 조회
  ///   (주의 / 경고 / 긴급 등급별, 대상자별 필터링 가능)
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String alerts = '/api/v1/alerts';

  /// DELETE /api/v1/alerts/clear-all
  /// - 보호자가 모든 경고 알림을 일괄 해제
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String alertsClearAll = '/api/v1/alerts/clear-all';

  /// DELETE /api/v1/alerts/{alertId}/clear
  /// - 보호자가 특정 경고 알림 1건을 해제
  /// ※ 대상자 앱에서는 호출하지 않음
  static String alertClear(int alertId) => '/api/v1/alerts/$alertId/clear';

  // ────────────────────────────────────────────────
  // [공통] 기기 관리
  // ────────────────────────────────────────────────

  /// PUT /api/v1/devices/fcm-token  { fcm_token: "..." }
  /// - 대상자: FCM Silent Push(heartbeat_trigger) 수신용 토큰 갱신
  /// - 보호자: 경고 알림(Push Notification) 수신용 토큰 갱신
  /// 앱 재설치·기기 변경 시 반드시 호출
  static const String devicesFcmToken = '/api/v1/devices/fcm-token';

  /// GET /api/v1/devices/me
  /// - 현재 로그인된 기기 정보 조회 (device_id, 플랫폼, FCM 토큰 등록 여부)
  /// - 대상자·보호자 모두 사용 가능
  static const String devicesMe = '/api/v1/devices/me';

  /// PUT /api/v1/devices/me/share-steps — 걸음수 공개 설정(표시만 바꿈)
  static const String devicesMeShareSteps = '/api/v1/devices/me/share-steps';

  /// POST /api/v1/devices/me/steps  { steps_delta, days }
  /// - [내 걸음수] 버튼 전용: 지금까지의 당일 누적 걸음수를 올리고 30일 이력을 받는다
  /// - ⚠️ **안부 보고(heartbeat)가 아니다** — 서버가 last_seen을 갱신하지 않고
  ///   보호자 Push도 보내지 않는다. 걸음수 확인이 안부 보고를 대신하면
  ///   미수신 체크(+2h)와 보호자 경고가 조용히 사라진다
  /// - 대상자 또는 invite_code를 가진 G+S 보호자만 호출 가능
  static const String devicesMeSteps = '/api/v1/devices/me/steps';

  /// POST /api/v1/devices/me/steps-backfill  { days: [{date, steps}] }
  /// - 지난 걸음수 채우기: 안부를 보내지 못한 날의 걸음수를 기기 기록으로 채운다
  /// - 서버가 값이 없는 **지난 날만** 차트 전용 기록으로 채운다(오늘·이미 값 있는 날은 건너뜀)
  /// - ⚠️ 안부 보고가 아니다 — last_seen·경고·보호자 Push를 건드리지 않는다
  static const String devicesMeStepsBackfill = '/api/v1/devices/me/steps-backfill';

  /// POST /api/v1/devices/me/app-opened — 대상자가 앱을 열었다. 보호자 경고가 떠 있으면 서버가 풀고
  /// "정상 복귀" Push를 1회 보낸다(긴급 도움 요청은 제외). ⚠️ 안부 보고가 아니다 — last_seen 불변
  static const String devicesMeAppOpened = '/api/v1/devices/me/app-opened';

  /// PUT /api/v1/devices/{deviceId}/heartbeat-schedule  { heartbeat_hour, heartbeat_minute }
  /// - 대상자 전용: heartbeat 예약 시각 변경
  /// - 기본값 09:30, 변경 시 WorkManager/BGTaskScheduler 재예약
  /// ※ 보호자 앱에서는 호출하지 않음
  static String heartbeatSchedule(String deviceId) =>
      '/api/v1/devices/$deviceId/heartbeat-schedule';

  // ────────────────────────────────────────────────
  // [공통] 앱 버전
  // ────────────────────────────────────────────────

  /// GET /api/v1/app/version-check  ?version=1.0.0&platform=android
  /// - 앱 실행 시 강제 업데이트 여부 및 최신 버전 정보 확인
  /// - 대상자·보호자 모두 사용
  static const String versionCheck = '/api/v1/app/version-check';

  // ────────────────────────────────────────────────
  // [보호자 전용] 알림 설정
  // ────────────────────────────────────────────────

  /// GET / PUT /api/v1/guardian/notification-settings
  /// - 보호자가 경고 등급별 Push 알림 수신 여부를 설정
  ///   (예: 주의 등급 알림 끄기, 긴급만 수신 등)
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String guardianNotificationSettings =
      '/api/v1/guardian/notification-settings';

  // ────────────────────────────────────────────────
  // [보호자 전용] 알림 목록
  // ────────────────────────────────────────────────

  /// GET /api/v1/notifications
  /// - 당일 보호자 알림 목록 조회 (시간순)
  /// - 서버가 매일 00:00 KST에 전날 알림 삭제 → 항상 당일 알림만 반환
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String notifications = '/api/v1/notifications';

  /// DELETE /api/v1/notifications
  /// - 당일 보호자 알림 전체 삭제
  /// ※ 대상자 앱에서는 호출하지 않음
  static const String notificationsDeleteAll = '/api/v1/notifications';
}
