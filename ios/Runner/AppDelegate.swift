import Flutter
import UIKit
import UserNotifications
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // iOS G+S는 BGTaskScheduler / WorkManager 백그라운드 태스크를 사용하지 않음
    // 로컬 알림(UserNotifications) + 앱 열기 자동 전송만으로 동작

    // Google Maps SDK 초기화 — Info.plist의 GMSApiKey에서 키 로드
    if let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String,
       !key.isEmpty, key != "YOUR_IOS_MAPS_API_KEY" {
      GMSServices.provideAPIKey(key)
    }

    // ⚠️ 확장이 남긴 전송 마커를 **Flutter 엔진 시작보다 먼저** 흡수한다.
    // 늦으면 Dart가 첫 조회에서 옛 값을 읽어 "오늘 미전송"으로 판단하고 중복 전송한다.
    SharedStore.importFromExtension()
    // 진단: 확장이 마지막으로 언제 무엇을 했는지 콘솔에 남긴다(`flutter logs`로 확인).
    // "확장이 돌았나 / 푸시가 도착했나"를 사후에 판정할 유일한 수단이다 —
    // 알림 표시만으로는 '오지 않음'과 '왔는데 표시가 억제됨'을 구분할 수 없다.
    // 확장이 남긴 최근 실행 기록을 전부 출력한다. 케이블 없이 며칠 두었다가
    // 한 번 연결해 앱을 열면 그동안의 실행이 한꺼번에 보인다.
    let ring = HeartbeatStore.group?.stringArray(forKey: HeartbeatStore.K.logRing) ?? []
    if ring.isEmpty {
      NSLog("[HeartbeatNSE] ring (없음)")
    } else {
      for (i, line) in ring.enumerated() {
        NSLog("[HeartbeatNSE] #%d %@", i + 1, line)
      }
    }

    // Flutter 엔진 + Firebase + 플러그인 초기화
    let result = super.application(application, didFinishLaunchingWithOptions: launchOptions)

    // 확장이 쓸 값(device_token·예약시각 등)을 App Group으로 내보낸다
    SharedStore.exportToExtension()
    observeSceneLifecycle()

    // 포그라운드 알림 배너 표시를 위해 delegate 설정
    UNUserNotificationCenter.current().delegate = self

    // Firebase 초기화 완료 후 APNs 등록
    application.registerForRemoteNotifications()

    return result
  }

  /// 씬 생명주기 관찰 등록 — 백그라운드 진입·포그라운드 복귀 때 확장과 값을 주고받는다.
  ///
  /// ⚠️ **이 앱은 씬 기반(Info.plist `UIApplicationSceneManifest` + `SceneDelegate`)이라
  /// `applicationDidEnterBackground`/`applicationWillEnterForeground`가 호출되지 않는다**
  /// (2026-12-11 시뮬레이터 실측: 콜드 실행 export만 반영되고 전환 때는 0회). 예전에는 그 두
  /// 메서드에 export/import를 두어 **콜드 실행과 예약 재설정(`armOfflineFallback`) 때만** 값이 넘어갔다.
  /// ⚠️ `SceneDelegate`에 `sceneWillEnterForeground`를 직접 구현하지 말 것 — `FlutterSceneDelegate`가
  /// 헤더에 선언하지 않은 채 구현하고 있어, Swift에서 같은 이름을 쓰면 super 호출 없이 **덮어써**
  /// Flutter 엔진의 생명주기 전달(Dart `AppLifecycleState`)이 끊길 수 있다. 그래서 씬 알림을 관찰한다.
  private func observeSceneLifecycle() {
    let nc = NotificationCenter.default
    // 백그라운드 진입 — 확장은 앱이 없는 동안 실행되므로 이 시점의 값이 확장이 보게 될 값이다.
    nc.addObserver(forName: UIScene.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
      SharedStore.exportToExtension()
    }
    // 포그라운드 복귀 — 확장이 보낸 사실을 먼저 흡수한다(Dart는 재개 처리에서 prefs를 reload해 읽는다).
    // ⚠️ import만으로는 부족하다. 포그라운드 마커(계측 ①)가 여기서 갱신되지 않으면, 백그라운드에 있던 앱을
    // 오늘 처음 띄운 경우 마커가 어제 날짜로 남아 확장이 `fg=N`으로 잘못 읽는다.
    nc.addObserver(forName: UIScene.willEnterForegroundNotification, object: nil, queue: .main) { _ in
      SharedStore.importFromExtension()
      SharedStore.exportToExtension()
    }
  }

  /// SceneDelegate 환경에서 FlutterViewController 조회
  private func getFlutterVC() -> FlutterViewController? {
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }?
      .rootViewController as? FlutterViewController
  }

  // 포그라운드에서 알림 수신 시 배너 표시 + Dart에 대시보드 갱신 전달
  // FCM 푸시만 대시보드 갱신 트리거 — 오늘의 안부 확인 메시지 로컬 알림(gs_deadman)은 제외
  // FCM 메시지는 gcm.message_id 필드를 항상 포함하므로 이를 구분자로 사용
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    let userInfo = notification.request.content.userInfo
    // 전달 완료 알림(확장 표시 `anbu_receipt`) — 탭 뒤 다시 올린 것이든 앱이 켜져 있을 때 온 것이든
    // **배너·소리 없이 알림센터에만** 둔다(확장이 단 .passive와 같은 강도, iOS 14엔 .passive가 없어 여기서 막는다).
    // 새 FCM 수신이 아니므로 대시보드 갱신도 부르지 않는다.
    if userInfo["anbu_receipt"] != nil {
      completionHandler([.list])
      return
    }
    let isFcmPush = userInfo["gcm.message_id"] != nil
    if isFcmPush, let vc = getFlutterVC() {
      let channel = FlutterMethodChannel(name: "kr.co.anbucheck/fcm", binaryMessenger: vc.engine.binaryMessenger)
      channel.invokeMethod("onForegroundMessage", arguments: NSNull())
    }
    completionHandler([.banner, .list, .sound, .badge])
  }

  // 알림 탭 시 처리
  // firebase_messaging iOS 플러그인은 FlutterSceneDelegate(scene-based 앱)를 지원하지 않아
  // onMessageOpenedApp / getInitialMessage()가 백그라운드/종료 상태에서 동작하지 않음
  // (FlutterFire #13212, #12398, #10356 — 공식 수정 미정)
  // → 포그라운드/백그라운드/종료 상태 모두 MethodChannel로 직접 Dart에 전달
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    // 나를 위한 안부의 [괜찮아요] — 앱을 열지 않고 여기서 끝낸다(Dart·firebase로 넘기지 않는다).
    if response.actionIdentifier == SharedStore.selfCareOkActionId {
      SelfCareOkButton.handle(response, completion: completionHandler)
      return
    }

    let userInfo = response.notification.request.content.userInfo
    let type = userInfo["type"] as? String ?? ""

    // 영수증 [📍 위치 전달하기] 버튼 — **채널 호출보다 먼저** 표시를 남긴다. 콜드 스타트에선 아래 채널이
    // 닿지 않을 수 있고 firebase 경로(getInitialMessage)는 어떤 버튼인지 모른다. Dart가 영수증 탭을 받으면
    // `takeShareTap`으로 꺼내 간다(한 번만, 2분 안에서만 — 남은 표시로 나중에 본문 탭이 위치를 보내지 않게).
    if response.actionIdentifier == SharedStore.shareLocationActionId {
      AppDelegate.shareTapAt = Date()
    }
    AppDelegate.repostReceiptIfNeeded(response)

    if let vc = getFlutterVC() {
      // Dart에서 lat/lng 등 부가 데이터까지 라우팅 분기에 활용하도록 userInfo 전체를
      // JSON 문자열로 전달. FCM이 내부적으로 추가하는 비-JSON 키가 섞여 있을 수 있으므로,
      // 문자열 value만 선별하고 실패 시 type 문자열로 폴백.
      var payload: String = type
      var stringMap: [String: String] = [:]
      for (k, v) in userInfo {
        if let key = k as? String, let value = v as? String {
          stringMap[key] = value
        }
      }
      if !stringMap.isEmpty,
         let jsonData = try? JSONSerialization.data(withJSONObject: stringMap, options: []),
         let jsonStr = String(data: jsonData, encoding: .utf8) {
        payload = jsonStr
      }
      let channel = FlutterMethodChannel(name: "kr.co.anbucheck/fcm", binaryMessenger: vc.engine.binaryMessenger)
      channel.invokeMethod("onNotificationTap", arguments: payload)
    }

    // firebase_messaging에도 위임 (종료 상태에서 getInitialMessage 경로 보존 + 플러그인 체인)
    super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
  }

  /// 영수증 버튼을 누른 시각 — `takeShareTap`이 한 번 꺼내 간다.
  static var shareTapAt: Date?

  /// 전달 완료 알림을 **탭했을 때** 같은 알림을 조용히 다시 올린다(2026-12-11 사용자 결정).
  ///
  /// iOS는 사용자가 알림 본문이나 [📍 위치 전달하기]를 탭하면 **시스템이** 알림센터에서 치우고, 앱이 막을 API가 없다.
  /// Android처럼 "사용자가 직접 지울 때까지" 남겨 버튼을 다시 누를 수 있게 하려는 우회다.
  /// - **탭(본문·버튼)일 때만** 다시 올린다. 밀어서 지운 것은 앱에 오지 않는다 — 카테고리에 `.customDismissAction`이
  ///   없기 때문이다. ⚠️ 그 옵션을 넣지 말 것(넣으면 지운 알림이 되살아나 "못 지우는 알림"이 된다 — 심사 위험).
  /// - 표시 강도는 원본과 같다 — 소리 없음·`.passive`, 앱이 켜져 있으면 `willPresent`가 `[.list]`로 막는다.
  /// - 식별자는 원본 그대로 — 다음 날 확장 알림(서버 `apns-collapse-id` 칸)이 같은 칸을 덮어써 쌓이지 않게.
  /// - 시스템이 탭한 알림을 치우는 것과 겹치지 않게 **잠깐 뒤에** 올린다(같은 식별자라 먼저 올리면 함께 지워질 수 있다).
  static func repostReceiptIfNeeded(_ response: UNNotificationResponse) {
    guard response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
    let request = response.notification.request
    guard request.content.userInfo["anbu_receipt"] != nil,
          let content = request.content.mutableCopy() as? UNMutableNotificationContent
    else { return }
    content.sound = nil
    content.badge = nil
    if #available(iOS 15.0, *) {
      content.interruptionLevel = .passive
    }
    let again = UNNotificationRequest(identifier: request.identifier, content: content, trigger: nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
      UNUserNotificationCenter.current().add(again) { error in
        if let error = error { NSLog("[Anbu] 전달 완료 알림 다시 올리기 실패: \(error.localizedDescription)") }
      }
    }
  }

  /// **앱이** 안부를 보내는 데 성공했을 때(확장이 못 돈 날) 남은 미전송 원본을 전달 완료 알림으로 바꾼다(2026-12-11 사용자 결정).
  ///
  /// 확장이 보낸 날은 확장이 푸시 내용을 전달 완료로 바꿔 띄우지만, 확장이 실패하면 원본("안부 확인이 필요합니다 /
  /// 터치해 주세요", type `heartbeat_push`, `anbu_receipt` 표시 없음)이 남는다. 앱이 그날 안부를 보내면:
  /// - 그 원본들을 지운다(보낸 뒤에도 남는 거짓 안내). 오프라인 폴백은 Dart `clearOfflineFallbackToday`가 지운다.
  /// - [showReceipt]면(예약 안부·수동 보고 모두 — Android `showDeliveredReceipt`와 같은 조건, 2026-12-12) **같은 자리에** 전달 완료
  ///   알림을 올린다 — 확장 영수증과 같은 내용(제목·안내·[📍 위치 전달하기] 카테고리·`anbu_receipt` 표시·무음·passive).
  ///   식별자는 원본 것(없으면 이미 떠 있는 전달 완료 알림 것, 그것도 없으면 서버 `apns-collapse-id` 값)이라 다음 날
  ///   확장 알림이 같은 칸을 덮어써 쌓이지 않는다. 이미 떠 있던 전달 완료 알림은 새 것으로 바뀐다(하나만 남김).
  ///   버튼 글자·안내가 캐시돼 있지 않으면 올리지 않는다(확장과 같은 규칙 — 표시 없이 뜬 영수증은 미전송처럼 보인다).
  /// [paused]면(구독이 끝나 안부 보내기가 멈춤) 전달 완료 대신 멈춤 안내(`nse_paused_*`)를 같은 자리에 올린다 — 위치 버튼·
  /// `anbu_receipt` 표시 없음, type `subscription_expired`(탭하면 구독 화면). 확장의 멈춤 안내와 같은 모양이다.
  static func replaceUnsentWithReceipt(showReceipt: Bool, paused: Bool = false, done: @escaping () -> Void) {
    let center = UNUserNotificationCenter.current()
    center.getDeliveredNotifications { delivered in
      let unsent = delivered.filter {
        let info = $0.request.content.userInfo
        return (info["type"] as? String) == "heartbeat_push" && info["anbu_receipt"] == nil
      }
      let ids = unsent.map { $0.request.identifier }
      if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }

      let pausedTitle = HeartbeatStore.text("nse_paused_title", fallback: "")
      let pausedBody = HeartbeatStore.text("nse_paused_body", fallback: "")
      if showReceipt && paused && !pausedTitle.isEmpty && !pausedBody.isEmpty {
        // 이미 떠 있는 전달 완료 알림(멈추기 전)·미전송 원본 자리를 이어받아 하나만 남긴다.
        let receiptIds = delivered
          .filter { $0.request.content.userInfo["anbu_receipt"] != nil || $0.request.content.userInfo["anbu_paused"] != nil }
          .map { $0.request.identifier }
        let identifier = ids.first ?? receiptIds.first ?? "anbu_heartbeat_push"
        let stale = receiptIds.filter { $0 != identifier }
        if !stale.isEmpty { center.removeDeliveredNotifications(withIdentifiers: stale) }
        let content = UNMutableNotificationContent()
        content.title = pausedTitle
        content.body = pausedBody
        content.userInfo = ["type": "subscription_expired", "anbu_paused": HeartbeatStore.today()]
        content.sound = nil
        if #available(iOS 15.0, *) {
          content.interruptionLevel = .passive
        }
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil)) { error in
          if let error = error { NSLog("[Anbu] 앱 전송 뒤 멈춤 안내 실패: \(error.localizedDescription)") }
          done()
        }
        return
      }

      let action = HeartbeatStore.text("nse_delivered_action", fallback: "")
      let hint = HeartbeatStore.text("nse_delivered_action_hint_ios", fallback: "")
      guard showReceipt, !action.isEmpty, !hint.isEmpty else { done(); return }

      // 이미 떠 있는 전달 완료 알림(확장·이전 앱 전송)·멈춤 안내(`anbu_paused` — 다시 구독한 날) — 첫 것의 식별자를
      // 이어받아 덮어쓰고 나머지는 지운다.
      let receiptIds = delivered
        .filter { $0.request.content.userInfo["anbu_receipt"] != nil || $0.request.content.userInfo["anbu_paused"] != nil }
        .map { $0.request.identifier }
      let identifier = ids.first ?? receiptIds.first ?? "anbu_heartbeat_push"
      let stale = receiptIds.filter { $0 != identifier }
      if !stale.isEmpty { center.removeDeliveredNotifications(withIdentifiers: stale) }

      let content = UNMutableNotificationContent()
      content.title = HeartbeatStore.text("nse_delivered_title", fallback: "✅ Wellness check sent")
      content.body = hint
      content.categoryIdentifier = SharedStore.receiptCategoryId
      content.userInfo = ["type": "heartbeat_push", "anbu_receipt": HeartbeatStore.today()]
      content.sound = nil
      if #available(iOS 15.0, *) {
        content.interruptionLevel = .passive
      }
      let request = UNNotificationRequest(
        identifier: identifier, content: content, trigger: nil)
      center.add(request) { error in
        if let error = error { NSLog("[Anbu] 앱 전송 뒤 전달 완료 알림 실패: \(error.localizedDescription)") }
        done()
      }
    }
  }

  /// 표시 중인 알림 정리 채널 — 엔진 수명 동안 유지해야 하므로 프로퍼티로 보관.
  private var notificationChannel: FlutterMethodChannel?

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    // 앱 포그라운드 진입 시 트레이에 쌓인 알림을 일괄 정리하는 채널.
    // getFlutterVC()는 scene 기반 앱에서 런치 직후 nil일 수 있으므로,
    // 엔진 초기화 시점의 applicationRegistrar.messenger()로 등록한다.
    //
    // ⚠️ **표시된(delivered) 알림만 지운다**(전달 영수증은 남긴다).
    //   removeAllPendingNotificationRequests를 절대 함께 부르지 말 것 —
    //   iOS 오프라인 폴백 알림(anbu_offline_<날짜>)은 pending으로 살아 있어야
    //   **망이 없는 날** 발화한다 — 그날 사용자에게 안부 전송을 알릴 유일한 수단이다
    //   (푸시는 망이 있어야 도착하므로 그 역할을 대신할 수 없다).
    //   (무료체험 종료 trial_ended 단발 예약도 동일하게 pending으로 살아있어야 한다.)
    let channel = FlutterMethodChannel(
      name: "kr.co.anbucheck/notifications",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      // 오프라인 폴백 알림 롤링 재무장 — Dart LocalAlarmService.schedule()이 호출한다.
      // 구현은 앱·확장이 공유하는 HeartbeatStore에 있다(확장도 전송 성공 시 같은 함수를
      // 부른다 — 두 벌로 나누면 규칙이 어긋난다).
      // 안부 보내기 멈춤 상태 — Dart가 서버 응답(안부·`/devices/me`)으로 알게 됐을 때 확장 쪽(App Group)에 적는다.
      // 멈추면 남은 미전송 예약도 지운다. 풀리면 이어지는 armOfflineFallback이 평소대로 심는다(2026-12-18).
      if call.method == "setSendBlocked" {
        let blocked = (call.arguments as? [String: Any])?["blocked"] as? Bool ?? false
        HeartbeatStore.sendBlocked = blocked
        if blocked { HeartbeatStore.clearAllOfflineFallbacks() }
        result(nil)
        return
      }

      if call.method == "armOfflineFallback" {
        let args = call.arguments as? [String: Any]
        let hour = args?["hour"] as? Int ?? 18
        let minute = args?["minute"] as? Int ?? 0
        // ⚠️ 폴백 재무장 **직전에** 최신값을 확장으로 밀어 넣는다.
        // 이 채널은 예약시각이 바뀐 순간에도 호출되는데, export를 다음 백그라운드
        // 진입까지 미루면 그 사이 확장이 **옛 예약시각으로 scheduled_key**를 만든다.
        SharedStore.exportToExtension()
        HeartbeatStore.rearmOfflineFallback(hour: hour, minute: minute)
        result(nil)
        return
      }

      // 오늘치 오프라인 폴백 제거 — Dart `_onHeartbeatSent`가 **앱이 전송했을 때** 호출한다.
      //
      // ⚠️ 확장이 아니라 **앱**이 안부를 보낸 날의 오발화를 막는 것이 목적이다.
      // 폴백을 지우는 경로는 원래 확장 성공(clearTodayOfflineFallback) 하나뿐이었다.
      // 그래서 사용자가 아침에 앱을 열어 안부가 나간 날에도 어제 심어둔 오늘치가 그대로
      // 남아 예약시각 +45분에 "인터넷이 연결되면…"이 떴다 — 망도 있고 안부도 갔는데.
      // (재무장의 `sentToday` 스킵으로는 못 막는다. **건너뛰는 것과 이미 심긴 것을
      //  지우는 것은 다르다.**)
      if call.method == "clearOfflineFallbackToday" {
        HeartbeatStore.clearTodayOfflineFallback()
        // 지난 날짜의 표시된 폴백도 함께 — 앱이 보낸 날에도 어제 알림이 남지 않게.
        // (채널 이름은 Dart 계약이라 그대로 둔다.)
        HeartbeatStore.clearPastDeliveredOfflineFallbacks()
        result(nil)
        return
      }

      // 앱이 안부를 보내는 데 성공했다(확장이 못 돈 날) — Dart `LocalAlarmService.onIosAppSent`.
      if call.method == "onAppSent" {
        let receipt = (call.arguments as? [String: Any])?["receipt"] as? Bool ?? false
        // 구독이 끝나 안부 보내기가 멈췄다(Dart `SendPauseStore`) — 같은 자리에 멈춤 안내를 올린다.
        let paused = (call.arguments as? [String: Any])?["paused"] as? Bool ?? false
        // ⚠️ 먼저 번역 문구·버튼 카테고리를 App Group으로 밀어 넣는다. 런치 직후 export는 Dart가 문구를 캐시하기
        // **전**이라 첫 설치 직후의 첫 전송에서는 hb_text_*가 비어, 전달 완료 알림이 뜨지 않았다(2026-12-12).
        SharedStore.exportToExtension()
        AppDelegate.replaceUnsentWithReceipt(showReceipt: receipt, paused: paused) { DispatchQueue.main.async { result(nil) } }
        return
      }

      // 영수증 [📍 위치 전달하기] 버튼을 눌러 앱이 열렸는가 — Dart가 영수증 탭을 받을 때 한 번 꺼낸다.
      if call.method == "takeShareTap" {
        let at = AppDelegate.shareTapAt
        AppDelegate.shareTapAt = nil
        result(at.map { Date().timeIntervalSince($0) < 120 } ?? false)
        return
      }

      // 전달 영수증 제거 — 대상자 역할이 끝났을 때 Dart `LocalAlarmService.cancel()`이 호출한다.
      // 영수증은 clearDelivered에서 살아남으므로 따로 지워야 한다(남으면 탭해 위치 공유를 시도한다).
      if call.method == "clearReceipts" {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
          let ids = delivered
            .filter { $0.request.content.userInfo["anbu_receipt"] != nil || $0.request.content.userInfo["anbu_paused"] != nil }
            .map { $0.request.identifier }
          if !ids.isEmpty {
            center.removeDeliveredNotifications(withIdentifiers: ids)
          }
          DispatchQueue.main.async { result(nil) }
        }
        return
      }

      guard call.method == "clearDelivered" else {
        result(FlutterMethodNotImplemented)
        return
      }
      // 전달 영수증(확장이 `anbu_receipt`를 넣은 알림)은 언제나 남긴다 — [📍 위치 전달하기] 버튼으로 현재 위치를
      // 보호자에게 보내는 알림이라 앱을 열었다고 지우면 그 기회가 사라진다(2026-12-08, PRD §2.5.2·§2.5.3).
      // 영수증은 서버 apns-collapse-id(`anbu_heartbeat_push`) 칸 하나라 남겨 둬도 쌓이지 않는다.
      // 2026-12-11 사용자 결정 — **알림 목록에서 볼 수 있는 알림만**, 그 알림을 탭해 목록으로 갈 때만
      // (`guardianTap` = true) 지운다. 허용목록이라 나머지는 남는다 — 전달 영수증(위치 버튼)·내 안부 미전송
      // (`heartbeat_push` 원본·`offline_fallback`)·구독 알림. 그 밖의 포그라운드 진입은 배지만 0으로 둔다.
      // type 목록은 Dart `FcmService._guardianListTapTypes`와 같아야 한다.
      // 표시된(delivered) 알림만 대상 — pending은 건드리지 않는다(위 ⚠️).
      let guardianTap = (call.arguments as? [String: Any])?["guardianTap"] as? Bool ?? false
      let listTypes: Set<String> = [
        "alert", "alert_emergency", "alert_urgent", "alert_warning", "alert_caution",
        "alert_resolved", "alert_cleared", "auto_report", "manual_report",
        "alert_info", "location_share",
      ]
      let center = UNUserNotificationCenter.current()
      center.getDeliveredNotifications { delivered in
        let ids: [String] = !guardianTap ? [] : delivered
          .filter { $0.request.content.userInfo["anbu_receipt"] == nil }
          .filter { listTypes.contains($0.request.content.userInfo["type"] as? String ?? "") }
          .map { $0.request.identifier }
        if !ids.isEmpty {
          center.removeDeliveredNotifications(withIdentifiers: ids)
        }
        DispatchQueue.main.async {
          if #available(iOS 16.0, *) {
            center.setBadgeCount(0)
          } else {
            UIApplication.shared.applicationIconBadgeNumber = 0
          }
          result(nil)
        }
      }
    }
    notificationChannel = channel
  }
}
