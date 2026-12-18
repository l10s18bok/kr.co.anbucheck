import 'dart:io';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:anbucheck/app/core/utils/notification_text_cache.dart';
import 'package:anbucheck/app/core/utils/send_pause_store.dart';

/// 매일 반복되는 안부 확인 안전망 로컬 알림 — **iOS 전용**.
///
/// **iOS**: heartbeat 예약 시각에 정확히 fire.
/// BGTaskScheduler를 사용하지 않으므로 이 알림 자체가 사용자 → 앱 진입 →
/// heartbeat 전송 트리거 역할 (PRIMARY). heartbeat 전송 성공 시 `_onHeartbeatSent`가
/// `cancel(_alarmId)` + 내일자 재예약을 수행한다(떠 있는 알림이든 예약된 알림이든
/// 동일 ID라 한 번에 제거).
///
/// **Android**: 더 이상 일일 안전망 로컬 알림을 예약하지 않는다 ([schedule]은
/// 기존 알림 cancel 후 즉시 return). 과거 heartbeat+3h + `matchDateTimeComponents.time`
/// 조합이 forceNextDay로 날짜를 내일로 밀어도 "그 시각의 다음 발생=오늘"로 당겨
/// 매일 오발화하던 결정적 버그가 있었다. Android 대상자 안부유도는 **서버 FCM 푸시**
/// (type `subject_safety_net`, 미수신 체크 = 예약시각 +2h)로 이관됐다 — 서버 발송이라
/// OEM이 worker/로컬알람을 죽인 상황(LAST-RESORT 시나리오)에도 도달한다.
///
/// Android의 `send_failed`(retry 3회 실패 즉시 안내)·`trial_ended`(무료체험 종료
/// 1회)·배터리/네트워크 안내 알림은 이 변경과 무관하게 그대로 동작한다.
class LocalAlarmService {
  static const _alarmId = 0x416C6172; // 'Alar' hex — 일일 안전망 알림 ID (플랫폼 공유)
  /// 옛 전송 실패 알림 ID('SFai' hex). 2026-12-08부터 실패 알림은 미전송 칸([unsentTag]+ID 0)에 뜬다 —
  /// 이 ID는 업데이트 전에 떠 있던 알림을 지우는 데만 쓴다.
  static const _legacySendFailedId = 0x53466169;

  /// **Android 미전송 알림 칸**(태그 + ID 0) — 서버 미전송 푸시(+60분·+2h `subject_safety_net`, FCM이 태그로
  /// ID 0에 게시), v2 실패(Kotlin), 알람·워커 실패([notifySendFailed])가 **모두 이 한 칸**을 쓴다(2026-12-08).
  /// 서버 푸시는 앱이 백그라운드면 시스템이 바로 띄워 "이미 떠 있으면 건너뛰기"를 할 수 없으므로, 같은 칸에
  /// 띄워 서로 덮어쓰게 하는 것이 미전송 알림을 하나만 남기는 유일한 방법이다. ⚠️ 칸을 나누지 말 것 —
  /// 같은 뜻의 알림이 2개 쌓인다(Kotlin `SAFETY_NET_TAG`·서버 `notification_tag`와 같아야 한다).
  static const unsentTag = 'anbu_safety_net';
  static const unsentId = 0;
  static const _trialEndedId = 0x5472456E; // 'TrEn' hex — 무료체험 종료 1회 알림 ID

  /// 전달 영수증 칸 — Kotlin `AnbuMessagingService`(RECEIPT_TAG·ID 0·RECEIPT_CHANNEL_ID)와 같아야 한다.
  static const _receiptId = 0;
  static const _receiptTag = 'anbu_receipt';
  static const _receiptChannelId = 'anbu_quiet';

  /// 무료체험 종료 1회성 알림 payload (탭 시 보호자 설정 화면으로 이동 → [구독하기]).
  static const trialEndedPayload = 'trial_ended';

  /// iOS G+S 오늘의 안부 확인 메시지 알림 payload.
  /// FcmService._handleNotificationTap이 이 값을 보고 G+S 라우팅을 실행.
  static const alarmPayload = 'gs_deadman';

  /// Android 안부 확인 안전망 알림 payload.
  /// 별도 라우팅 없이 앱 포그라운드 전환만 트리거 — 컨트롤러 onResumed가
  /// 자동 전송을 처리한다. (iOS의 `gs_deadman`과 분리해 subject 모드 사용자가
  /// 잘못 G+S 라우팅으로 빠지지 않도록 한다.)
  static const safetyNetPayload = 'safety_net';

  static const sendFailedPayload = 'send_failed';

  /// Android "✅ 안부 전달 완료" 영수증 payload 접두사 — `receipt_<yyyy-MM-dd>`(영수증을 띄운 날짜).
  /// 탭 처리 진입점이 [safetyNetPayload]로 바꿔 기존 경로(안부 홈 이동·이미 전달됨 안내)를 그대로 탄다.
  /// 미전송 알림과 구분하는 유일한 표시다. v2 영수증(Kotlin)도 같은 형식의 탭 타입을 쓴다.
  ///
  /// 위치 공유(2026-12-11 사용자 결정): **본문 탭은 앱만 연다**(위치도, 묻는 스낵바도 없음).
  /// 영수증의 [📍 위치 전달하기] 버튼을 눌렀을 때만 확인 없이 바로 보낸다 — 실수로 탭해 위치가 나가지
  /// 않게. 날짜(오늘/어제)로 나누지 않는다. 미전송 알림은 지금처럼 탭 → 안부 재전송 → 물어본 뒤 보내기.
  static const receiptPayloadPrefix = 'receipt_';

  /// v2 영수증(Kotlin) 버튼 탭 타입 접두사 — `receipt_share_<yyyy-MM-dd>`. [receiptPayloadPrefix]로도
  /// 시작하므로 [isReceiptTap]도 참이다(영수증 경로를 그대로 타고 위치만 더 보낸다).
  static const receiptSharePrefix = 'receipt_share_';

  /// 영수증 버튼 id — Dart 영수증(Android) 액션 id이자 iOS 카테고리 액션 식별자(AppDelegate와 같아야 한다).
  static const shareLocationActionId = 'anbu_share_location';

  /// 전달 완료 영수증(본문 또는 버튼) 탭인가.
  static bool isReceiptTap(String? payload) =>
      payload != null && payload.startsWith(receiptPayloadPrefix);

  /// v2 영수증의 [📍 위치 전달하기] 버튼 탭인가.
  static bool isReceiptShareTap(String? type) =>
      type != null && type.startsWith(receiptSharePrefix);

  static FlutterLocalNotificationsPlugin? _plugin;

  static const _androidChannelId = 'anbu_alerts';

  /// FcmService 초기화 후 반드시 호출 — 초기화된 플러그인 인스턴스 공유
  static void setPlugin(FlutterLocalNotificationsPlugin plugin) {
    _plugin = plugin;
  }

  /// 플러그인이 미초기화 상태일 때 (백그라운드 isolate) 직접 초기화
  static Future<void> _ensureInitialized() async {
    if (_plugin != null) return;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: true,
          requestBadgePermission: true,
          requestSoundPermission: true,
        ),
      ),
    );
    _plugin = plugin;
    debugPrint('[LocalAlarm] 플러그인 자체 초기화 완료 (백그라운드 isolate)');
  }

  /// 일일 안부 확인 안전망 로컬 알림 등록.
  ///
  /// - **iOS**: heartbeat 예약 시각에 매일 반복 fire (PRIMARY 트리거).
  ///   `matchDateTimeComponents: DateTimeComponents.time` — 한 번 등록하면 OS가
  ///   매일 같은 시각에 자동 발화. 같은 ID로 재등록 시 기존 예약을 덮어쓰므로
  ///   취소 없이 idempotent. **최초 설치·재설치 복원·예약시각 변경 시에만 호출**.
  /// - **Android**: 예약하지 않음 — 기존 알림 cancel 후 즉시 return.
  ///   (서버 FCM 푸시 `subject_safety_net`으로 이관, 클래스 doc 참조)
  static Future<void> schedule(int heartbeatHour, int heartbeatMinute) async {
    await _ensureInitialized();

    // Android: 일일 안부 확인 안전망 로컬 알림을 더 이상 예약하지 않는다.
    //   heartbeat+3h + matchDateTimeComponents.time(매일 반복) 조합이, 전송 성공 후
    //   forceNextDay로 날짜를 내일로 밀어도 플러그인이 "그 시각의 다음 발생=오늘"로
    //   당겨 발화하던 결정적 오발화 버그가 있었다. Android 대상자 안부유도는
    //   서버 FCM 푸시(type 'subject_safety_net', 미수신 체크 = 예약시각 +2h)로 이관됨.
    //   업그레이드 기기 잔존 알림은 이 cancel로 정리된다.
    //   (send_failed·trial_ended·iOS 정시 알림은 무관.)
    if (Platform.isAndroid) {
      await _cancelInternal(); // 업그레이드 기기 잔존 알림 정리
      debugPrint('[LocalAlarm] Android 일일 안전망 알림 미예약 — 서버 푸시(subject_safety_net)로 이관');
      return;
    }

    // iOS: 정시 `gs_deadman` 일일 알림을 **더 이상 예약하지 않는다.**
    //
    // 그 알림은 "매일 안부를 보내라"는 주 트리거였고, 사용자가 **탭해야** 전송됐다.
    // 이제는 서버가 예약시각 정각에 보내는 트리거 푸시를 Notification Service
    // Extension이 받아 **탭 없이** 전송하므로 그 역할이 사라졌다.
    //
    // 대신 로컬 알림은 **오프라인 전용 최후 보루**로 역할이 바뀐다:
    //   망 있음 → 푸시 도착 → 확장이 전송하고 그날치 폴백 알림을 pending에서 제거
    //   망 없음 → 푸시 자체가 안 옴 → 살아남은 폴백 알림이 "인터넷 연결 확인"으로 발화
    //
    // ⚠️ iOS 로컬 알림은 "망이 없을 때만 뜨게" 만들 수 없다 — 앱이 죽어 있어 조건을
    // 판단할 주체가 없기 때문이다. 그래서 조건을 뒤집어 무조건 심어두고 확장이 지운다.
    // (확장이 다른 프로세스가 심은 pending을 제거할 수 있음은 실측으로 확인됐다 —
    //  .claude/docs/ios_nse_field_notes.md)
    //
    // 재무장 구현은 앱·확장이 공유하는 네이티브 HeartbeatStore에 있다. Dart로 옮기면
    // 확장이 쓰는 규칙과 두 벌이 되어 조용히 어긋난다.
    await _cancelInternal(); // 업그레이드 기기에 남은 gs_deadman 잔존 알림 정리
    try {
      await _iosNotificationChannel.invokeMethod<void>('armOfflineFallback', {
        'hour': heartbeatHour,
        'minute': heartbeatMinute,
      });
      debugPrint('[LocalAlarm] iOS 오프라인 폴백 재무장: $heartbeatHour:${heartbeatMinute.toString().padLeft(2, '0')} +15분, 7일 롤링');
    } catch (e) {
      debugPrint('[LocalAlarm] iOS 오프라인 폴백 재무장 실패: $e');
    }
  }

  /// 오늘치 오프라인 폴백 알림을 pending·표시 양쪽에서 제거한다 (iOS 전용).
  ///
  /// ⚠️ **앱이 안부를 보낸 날의 오발화를 막는다.** 폴백을 지우는 경로는 원래
  /// 확장 성공 하나뿐이었다(`HeartbeatStore.clearTodayOfflineFallback`). 그래서
  /// 사용자가 아침에 앱을 열어 안부가 나간 날에도 어제 심어둔 오늘치가 남아
  /// 예약시각 +45분에 "인터넷이 연결되면 이 알림을 눌러 주세요"가 떴다 —
  /// 망도 있고 안부도 전달된 상태에서.
  ///
  /// 재무장(`schedule()`)의 `sentToday` 스킵으로는 막을 수 없다. **다시 심지 않는 것과
  /// 이미 심긴 것을 지우는 것은 다르다.**
  ///
  /// Android는 오프라인 폴백 자체가 없어 no-op.
  static Future<void> clearOfflineFallbackToday() async {
    if (!Platform.isIOS) return;
    try {
      await _iosNotificationChannel
          .invokeMethod<void>('clearOfflineFallbackToday');
    } catch (e) {
      debugPrint('[LocalAlarm] iOS 오프라인 폴백 제거 실패: $e');
    }
  }

  /// iOS: **앱이** 안부를 보내는 데 성공했을 때 — 남은 미전송 원본(확장이 못 돈 `heartbeat_push`)을 지우고,
  /// [receipt]면 같은 자리에 전달 완료 알림([📍 위치 전달하기] 버튼)을 올린다(2026-12-11 사용자 결정 — Android
  /// [showDeliveredReceipt]와 같게). 구현은 AppDelegate `replaceUnsentWithReceipt`.
  static Future<void> onIosAppSent({required bool receipt}) async {
    if (!Platform.isIOS) return;
    try {
      // paused: 구독이 끝나 안부 보내기가 멈췄다 — 같은 자리에 "전달 완료" 대신 멈춤 안내(AppDelegate).
      await _iosNotificationChannel.invokeMethod<void>('onAppSent',
          {'receipt': receipt, 'paused': receipt && await SendPauseStore.get()});
    } catch (e) {
      debugPrint('[LocalAlarm] iOS 전송 성공 알림 처리 실패: $e');
    }
  }

  /// 일일 안전망 알림 취소 (예약 + 표시 중인 알림 모두 제거).
  /// 양 플랫폼 모두에서 동작 — 401 세션 만료, G+S 비활성화, 모드 전환 등에서 호출.
  static Future<void> cancel() async {
    await _cancelInternal();
    // 대상자 역할이 끝났으면(401·G+S 해제·모드 전환·탈퇴) 전달 영수증도 지운다 — 영수증은 트레이 정리에서
    // 살아남으므로(§2.5.2 예외) 남겨 두면 대상자가 아닌 사람이 탭해 위치 공유를 시도하게 된다.
    await clearReceipts();
  }

  /// 표시 중인 전달 영수증 제거 — **대상자 역할이 끝났을 때만**([cancel]) 부른다.
  /// 그 밖에는 앱이 영수증을 지우지 않는다(탭·버튼·위치 공유 뒤에도 남김, 2026-12-11) — 사용자가 직접 지우거나
  /// 다음 날 영수증이 같은 칸을 덮어쓸 때까지 남는다. Android는 영수증 칸(태그+ID 0, Kotlin v2와 공유),
  /// iOS는 확장이 `anbu_receipt` 표시를 단 알림(AppDelegate `clearReceipts`). 실패는 삼킨다.
  /// iOS: 영수증 [📍 위치 전달하기] 버튼으로 앱이 열렸는가(AppDelegate가 남긴 표시를 한 번 꺼낸다).
  static Future<bool> takeIosShareTap() async {
    if (!Platform.isIOS) return false;
    try {
      return await _iosNotificationChannel.invokeMethod<bool>('takeShareTap') ??
          false;
    } catch (e) {
      debugPrint('[LocalAlarm] 버튼 탭 표시 읽기 실패: $e');
      return false;
    }
  }

  static Future<void> clearReceipts() async {
    try {
      if (Platform.isAndroid) {
        await _ensureInitialized();
        await _plugin!.cancel(id: _receiptId, tag: _receiptTag);
      } else {
        await _iosNotificationChannel.invokeMethod<void>('clearReceipts');
      }
    } catch (e) {
      debugPrint('[LocalAlarm] 영수증 제거 실패: $e');
    }
  }

  /// heartbeat 전송이 retry 3회 모두 실패해 pending 큐에 적재됐을 때 호출 (Android 전용).
  /// 사용자가 인지해야 할 상황을 정보성 알림으로 전달하며, 통신이 돌아오면 다음 워커
  /// 발화가 자동 재전송하므로 강한 액션을 요구하지 않는다.
  ///
  /// ⚠️ **제목은 원인을 특정하지 않는다** — iOS 오프라인 폴백과 같은 문장
  /// (`offline_alarm_title`)을 쓴다. 예전 제목 `notification_send_failed_title`
  /// (`📶 인터넷 연결을 확인해주세요`)은 **거짓일 수 있다**: 2026-08-28 MIUI 실측에서
  /// LTE가 `CONNECTED`+`VALIDATED`인데도 `effective=APP_STANDBY` 방화벽에 막혀 이
  /// 알림이 떴다(`android_scheduling_field_notes.md` — "부수 확인 — 인터넷 연결을
  /// 확인해 주세요 알림이 거짓 원인임이 실증됐다"). 그 사용자는 통신을
  /// 의심하며 엉뚱한 곳을 보게 된다. 이 알림이 참인 조건은 하나뿐이다 —
  /// **오늘 안부가 아직 나가지 않았다.** iOS가 같은 이유로 먼저 고쳤다
  /// (PRD-FrontEnd §2.2.1 불변 규칙 3). **원인을 단정하는 문구로 되돌리지 말 것.**
  ///
  /// **본문도 iOS와 같은 문장**(`offline_alarm_body`)을 쓴다 — 안드로이드에서도 탭하면
  /// 앱이 열려 2차 안전망이 전송하므로 "눌러 주시면 보호자에게 안부를 전합니다"가 그대로
  /// 참이고, 양 플랫폼이 같은 상황에서 다른 말을 할 이유가 없다. 옛 키
  /// (`notification_send_failed_title`/`_body`)는 2026-10-05 번역 파일에서 삭제됐다.
  static Future<void> notifySendFailed() async {
    if (Platform.isIOS) return;
    await _ensureInitialized();

    final title = await NotificationTextCache.get(
        'offline_alarm_title',
        fallback: "💗 Your wellness check hasn't been sent yet");
    final body = await NotificationTextCache.get(
        'offline_alarm_body',
        fallback: 'Please tap this notification once.\n'
            'Tapping it sends your wellness check to your guardians.');
    final channelName = await NotificationTextCache.get(
        'noti_channel_name', fallback: 'Anbu Alerts');

    await _plugin!.show(
      id: unsentId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          // 실패가 지속되면 periodic 폴링이 15분마다 이 알림을 재호출할 수 있다.
          // onlyAlertOnce로 동일 ID 재표시는 소리/헤드업 없이 조용히 갱신만 한다
          // (첫 1회만 알림). cancelSendFailed로 ID 취소 후 재표시되면 다시 1회 알림.
          onlyAlertOnce: true,
          // 서버 미전송 푸시·v2 실패와 같은 칸 — 이미 떠 있으면 조용히 덮어써 하나만 남는다.
          tag: unsentTag,
        ),
      ),
      payload: sendFailedPayload,
    );
    debugPrint('[LocalAlarm] 전송 실패 알림 표시');
  }

  /// 전송 실패 알림 제거 (Android 전용).
  /// heartbeat 전송 성공(예: 사용자가 알림 탭 → 앱 진입 → 자동 재전송) 직후 호출하여
  /// 잔존 알림이 사용자 혼동을 일으키지 않도록 한다.
  static Future<void> cancelSendFailed() async {
    if (Platform.isIOS) return;
    await _ensureInitialized();
    await _plugin!.cancel(id: unsentId, tag: unsentTag);
    await _plugin!.cancel(id: _legacySendFailedId); // 업데이트 전에 떠 있던 옛 칸
  }

  /// 조용한 "✅ 안부 전달 완료" 영수증 (Android 전용) — 알람·워커·앱이 오늘 안부를 보낸 날(예약 안부·수동 보고 모두,
  /// 2026-12-12부터 수동 보고도 — 이미 떠 있으면 같은 칸이라 새 것으로 바뀐다).
  ///
  /// FCM v2가 보낸 날은 Kotlin `AnbuMessagingService.receipt()`가 같은 영수증을 띄운다(v2는 보이는
  /// 알림이라 숨길 수 없다). 이 메서드가 없으면 "v2로 구제된 날만 알림이 뜨는" 들쭉날쭉한 동작이 돼
  /// 사용자가 헷갈린다(2026-11-30 사용자 결정 — iOS 확장 영수증처럼 매일 같은 알림).
  ///
  /// ⚠️ **칸(태그+ID)을 Kotlin 영수증과 같게 유지할 것** — `anbu_receipt` / 0 / 채널 `anbu_quiet`.
  /// 같은 칸이라 어제 영수증이 남아 있으면 오늘 것이 덮어쓰고, 같은 날 v2와 둘 다 성공해도 **항상 하나만**
  /// 보인다. 태그를 `anbu_safety_net`으로 바꾸지 말 것 — `cancelSubjectSafetyNet()`·+2h 푸시가 지운다.
  /// 탭은 payload `receipt_<날짜>` → 진입점이 `safety_net`으로 바꿔 안부 홈 + "이미 @time에 전달됨" 안내를 탄다.
  /// 본문 탭은 앱만 열고, [📍 위치 전달하기] 버튼([shareLocationActionId])만 위치를 바로 보낸다
  /// (v2·iOS 영수증과 같은 결과 — `LocationShareService`).
  /// 실패해도 던지지 않는다 — 전송 성공 경로에서 불린다(알림 권한 꺼짐 등).
  static Future<void> showDeliveredReceipt() async {
    if (!Platform.isAndroid) return;
    // 구독이 끝나 안부 보내기가 멈췄으면(서버 응답 `blocked`) "전달 완료" 대신 멈춤 안내를 같은 칸에 — 받을 사람이
    // 없는데 전달했다고 하지 않는다. 전송 자체는 성공이라 나머지 정리는 호출부가 그대로 한다.
    if (await SendPauseStore.get()) {
      await _showPausedNotice();
      return;
    }
    try {
      await _ensureInitialized();
      final title = await NotificationTextCache.get(
          'nse_delivered_title', fallback: '✅ Anbu');
      final delivered = await NotificationTextCache.get('nse_delivered_body');
      // [📍 위치 전달하기] 버튼(2026-12-11) — 버튼 글자와 그 버튼을 안내하는 본문이 **둘 다 캐시돼 있을 때만**
      // 단다. 그때 본문은 안내 문장 하나다("오늘의 안부를 보호자에게 전달했습니다"는 제목과 겹쳐 뺐다).
      // 캐시가 비면(업데이트 뒤 앱을 아직 안 연 기기) 버튼 없이 옛 본문 + 일반 안전망 탭(= 물어본 뒤 보내기).
      // ⚠️ 굵게·크게 서식은 못 넣는다 — 플러그인이 버튼 글자에 색 서식만 넘긴다(v2 영수증도 같게 맞춘다).
      final action = await NotificationTextCache.get('nse_delivered_action');
      final hint =
          await NotificationTextCache.get('nse_delivered_action_hint_android');
      final withButton = action.isNotEmpty && hint.isNotEmpty;
      final body = withButton ? hint : delivered;
      await _plugin!.show(
        id: _receiptId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _receiptChannelId,
            // Kotlin이 먼저 만들었으면 기존 채널 이름이 유지된다(같은 규칙 — 영수증 제목).
            title,
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
            onlyAlertOnce: true,
            // 탭해도 지우지 않는다(2026-12-11) — 사용자가 직접 밀어 지우기 전까지 남아 버튼을 다시 누를 수 있게.
            // 칸이 하나(태그+ID 0)라 다음 날 것이 덮어써 쌓이지 않는다.
            autoCancel: false,
            icon: '@mipmap/ic_launcher',
            tag: _receiptTag,
            // 긴 언어에서도 안내 문장이 잘리지 않게 펼침을 허용한다.
            styleInformation: BigTextStyleInformation(body),
            // showsUserInterface: 앱을 화면에 띄운 뒤 위치를 얻는다(백그라운드 위치를 쓰지 않는다 — CLAUDE.md).
            // false면 백그라운드 응답 핸들러로 빠져 위치를 얻을 수 없다.
            actions: withButton
                ? [
                    AndroidNotificationAction(
                      shareLocationActionId,
                      action,
                      showsUserInterface: true,
                      // 눌러도 알림을 남긴다 — 위치를 보낸 뒤에도 다시 보낼 수 있게(사용자가 지울 때까지).
                      cancelNotification: false,
                    ),
                  ]
                : null,
          ),
        ),
        payload: !withButton
            ? safetyNetPayload
            : '$receiptPayloadPrefix${formatYmd(DateTime.now())}',
      );
    } catch (e) {
      debugPrint('[LocalAlarm] 영수증 표시 실패: $e');
    }
  }

  /// "안부 보내기가 멈춰 있습니다" (Android) — 영수증과 **같은 칸**(태그 `anbu_receipt`·ID 0·채널 `anbu_quiet`)에
  /// 띄운다. Kotlin v2(`AnbuMessagingService.paused()`)도 같은 칸·같은 문구라, 어느 경로가 보내도 하나만 남는다.
  /// 위치 버튼은 달지 않는다(받을 사람이 없다). 탭하면 구독 화면(`subscription_expired`). 캐시가 비면 띄우지 않는다.
  static Future<void> _showPausedNotice() async {
    try {
      await _ensureInitialized();
      final title = await NotificationTextCache.get('nse_paused_title');
      final body = await NotificationTextCache.get('nse_paused_body');
      if (title.isEmpty || body.isEmpty) return;
      await _plugin!.show(
        id: _receiptId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _receiptChannelId,
            await NotificationTextCache.get('nse_delivered_title', fallback: '✅ Anbu'),
            importance: Importance.low,
            priority: Priority.low,
            playSound: false,
            enableVibration: false,
            onlyAlertOnce: true,
            icon: '@mipmap/ic_launcher',
            tag: _receiptTag,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
        payload: 'subscription_expired',
      );
    } catch (e) {
      debugPrint('[LocalAlarm] 멈춤 안내 표시 실패: $e');
    }
  }

  /// 무료체험 종료 1회성 로컬 알림 예약 — **최초 설치 보호자 전용**.
  /// 체험 만료 시각([fireAt], 서버 register 응답의 expires_at = 가입 +90일)에 단발로 발화.
  /// 일일 안전망과 달리 `matchDateTimeComponents` 없이 1회만 fire하며, 고유 ID(`_trialEndedId`)라
  /// `cancel(_alarmId)`/`cancelSendFailed` 등 기존 ID 지정 취소에는 영향받지 않는다(전체 취소 코드 없음).
  /// 결제(구독) 성공 또는 탈퇴/모드변경 시 [cancelTrialEnded]로 명시 취소한다.
  /// [title]/[body]는 포그라운드(onboarding)에서 `.tr`로 해석해 전달하므로 캐시가 필요 없다(1회 예약).
  static Future<void> scheduleTrialEnded(
    DateTime fireAt, {
    required String title,
    required String body,
  }) async {
    await _ensureInitialized();
    final scheduled = tz.TZDateTime.from(fireAt, tz.local);
    if (!scheduled.isAfter(tz.TZDateTime.now(tz.local))) {
      debugPrint('[LocalAlarm] 체험 종료 알림 스킵 — 이미 지난 시각 $scheduled');
      return;
    }
    final channelName = await NotificationTextCache.get(
        'noti_channel_name', fallback: 'Anbu Alerts');

    await _plugin!.zonedSchedule(
      id: _trialEndedId,
      title: title,
      body: body,
      scheduledDate: scheduled,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          channelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      // matchDateTimeComponents 없음 → 1회성 (반복 안 함)
      payload: trialEndedPayload,
    );
    debugPrint('[LocalAlarm] 체험 종료 알림 예약: $scheduled');
  }

  /// 무료체험 종료 1회성 알림 취소 — 구독 성공/탈퇴/모드변경 시 호출.
  static Future<void> cancelTrialEnded() async {
    await _ensureInitialized();
    await _plugin!.cancel(id: _trialEndedId);
  }

  /// 서버 FCM 푸시 `subject_safety_net` 알림 취소 (Android 전용).
  /// `subject_safety_net` 안전망 알림을 트레이에서 제거한다.
  ///
  /// heartbeat 전송 성공(`_onHeartbeatSent`) 시 호출된다.
  ///
  /// `screen_state` 네이티브 채널의 `cancelNotificationsByTag`를 통해
  /// OS가 실제로 표시 중인 알림의 (tag, id) 쌍을 직접 조회 후 취소한다.
  /// — Firebase가 background에서 표시한 알림이든, 앱 포그라운드 중
  ///   flutter_local_notifications로 표시한 알림이든 id 가정 없이 모두 제거된다.
  /// — `screen_state` 채널은 WorkManager 백그라운드 isolate에서도 동작이
  ///   검증된 경로다 (isInteractive와 동일 메커니즘).
  static const _screenStateChannel = MethodChannel('kr.co.anbucheck/screen_state');

  static Future<void> cancelSubjectSafetyNet() async {
    if (Platform.isIOS) return;
    try {
      final matched = await _screenStateChannel.invokeMethod<int>(
        'cancelNotificationsByTag',
        {'tag': unsentTag},
      );
      debugPrint('[LocalAlarm] cancelSubjectSafetyNet: activeNotifications 매칭=$matched');
    } catch (e) {
      debugPrint('[LocalAlarm] cancelSubjectSafetyNet 실패: $e');
    }
  }

  /// iOS 표시 중인 알림 정리 채널 (AppDelegate에서 등록).
  static const _iosNotificationChannel =
      MethodChannel('kr.co.anbucheck/notifications');

  /// 트레이에서 **알림 목록 페이지에서 볼 수 있는 알림만** 지운다(2026-12-11 사용자 결정).
  ///
  /// - [guardianTap] = true: 보호자 알림을 탭해 알림 목록으로 들어갈 때(`FcmService._clearTrayIfGuardianTap`) —
  ///   목록에서 전부 보게 되니 그때만, 서버 보호자 알림(걸음수·활동량·미전송 경고·긴급·위치 등)을 지운다.
  ///   Android는 태그 `anbu_subject_<대상자 id>`, iOS는 type 허용목록으로 고른다.
  /// - [guardianTap] = false: 포그라운드 진입마다 — 아무것도 지우지 않는다(iOS 배지만 0).
  /// - 어느 쪽이든 **남는 것**: 전달 완료 영수증([📍 위치 전달하기] 버튼, 사용자가 지울 때까지), **내 안부 미전송 알림**
  ///   (Android 칸 [unsentTag]은 전송 성공 경로 [cancelSubjectSafetyNet]가 지운다), 구독 알림.
  ///   ⚠️ 허용목록을 넓히거나 "전부 지우기"로 되돌리지 말 것 — 내 미전송 안내·위치 버튼이 사라진다.
  ///
  /// ⚠️ **불변 규칙 — 예약(pending)은 절대 건드리지 않는다.**
  ///   - `FlutterLocalNotificationsPlugin.cancelAll()`을 쓰지 말 것.
  ///     이 API는 표시 중인 알림과 **예약된 알림을 함께** 제거한다.
  ///   - iOS 일일 안전망 알림([schedule], `matchDateTimeComponents.time`)은
  ///     pending 반복 요청으로 살아 있어야 매일 발화하며 iOS G+S의 PRIMARY
  ///     heartbeat 트리거다. 이를 지우면 iOS 안부 전송이 조용히 중단된다.
  ///   - 무료체험 종료 알림([scheduleTrialEnded])도 pending 단발 예약이라 동일.
  ///   따라서 Android는 `activeNotifications`(posted 전용)에서 골라 `cancel`,
  ///   iOS는 `getDeliveredNotifications`에서 골라 `removeDeliveredNotifications`로 네이티브에서 지운다.
  ///
  /// [cancelSubjectSafetyNet]/[cancelSendFailed]를 대체하지 않는다 —
  /// 그쪽은 WorkManager 백그라운드 isolate(앱 미포그라운드)에서 호출되는 경로다.
  static Future<void> clearDeliveredNotifications({bool guardianTap = false}) async {
    try {
      if (Platform.isAndroid) {
        if (!guardianTap) return;
        await _screenStateChannel
            .invokeMethod<void>('clearDeliveredNotifications');
      } else {
        await _iosNotificationChannel
            .invokeMethod<void>('clearDelivered', {'guardianTap': guardianTap});
      }
      debugPrint('[LocalAlarm] 알림 목록 알림 정리(guardianTap=$guardianTap)');
    } catch (e) {
      debugPrint('[LocalAlarm] clearDeliveredNotifications 실패: $e');
    }
  }

  /// 내부 취소 (schedule 내에서도 호출)
  static Future<void> _cancelInternal() async {
    await _ensureInitialized();
    await _plugin!.cancel(id: _alarmId);
  }
}
