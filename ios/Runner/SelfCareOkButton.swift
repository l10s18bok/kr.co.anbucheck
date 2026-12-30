import CoreMotion
import UIKit
import UserNotifications

/// "나를 위한 안부"의 매일 묻는 알림에 달린 [괜찮아요] 버튼 — **앱을 화면에 띄우지 않고** 서버에 전한다.
/// Android `SelfCareOkReceiver`와 같은 동작이다.
///
/// 1. `POST /self-care/confirm` → 결과 알림을 같은 자리에 띄운다. **서버가 받았을 때만** "확인되었습니다".
/// 2. 오늘 안부가 아직 안 나갔으면 이어서 안부도 보낸다(보호자에게 가는 오늘 안부). 보통은 확장이 이 알림을
///    받을 때 이미 보냈으므로, 확장이 못 돈 날에만 해당한다. 실패해도 결과 알림은 바꾸지 않는다.
///
/// Dart로는 넘기지 않는다 — 앱이 꺼져 있었으면 이때 화면도 Flutter 엔진도 없다.
enum SelfCareOkButton {
  /// 서버 `data.type`. 실패 알림도 이 값이라 본문을 누르면 앱이 열리며 확인한다.
  static let type = "self_care_check"
  /// 확인된 뒤의 알림 — 눌러도 앱만 열린다(Dart에 이 값을 처리하는 곳이 없다).
  private static let doneType = "self_care_done"

  private static let confirmTimeout: TimeInterval = 8
  private static let heartbeatTimeout: TimeInterval = 8
  private static let stepTimeout: TimeInterval = 3
  /// 시스템이 누른 알림을 치우는 것과 겹치지 않게 잠깐 뒤에 올린다(같은 식별자라 먼저 올리면 함께 지워질 수 있다).
  private static let repostDelay: TimeInterval = 1

  static func handle(_ response: UNNotificationResponse, completion: @escaping () -> Void) {
    let identifier = response.notification.request.identifier
    let tappedAt = Date()
    var task = UIBackgroundTaskIdentifier.invalid
    let end = {
      guard task != .invalid else { return }
      UIApplication.shared.endBackgroundTask(task)
      task = .invalid
    }
    task = UIApplication.shared.beginBackgroundTask(withName: "self_care_ok", expirationHandler: end)

    confirm { code, message in
      HeartbeatStore.log("self-care ok http=\(code)")
      let ok = (200...299).contains(code)
      // 404: 등록을 해지한 뒤 남아 있던 알림 — 물어볼 일이 없어졌다.
      let content = ok ? doneContent(message) : (code == 404 ? nil : failedContent())
      let wait = max(0, repostDelay - Date().timeIntervalSince(tappedAt))
      DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
        show(content, identifier: identifier) {
          completion()
          guard ok else { end(); return }
          sendHeartbeatIfNeeded { DispatchQueue.main.async { end() } }
        }
      }
    }
  }

  // MARK: - 결과 알림

  private static func doneContent(_ message: String?) -> UNMutableNotificationContent {
    let content = UNMutableNotificationContent()
    content.title = HeartbeatStore.text("self_care_ok_done_title", fallback: "✅")
    content.body = message ?? HeartbeatStore.text("self_care_ok_done_body", fallback: "")
    content.userInfo = ["type": doneType]
    return content
  }

  /// 버튼을 남겨 다시 누를 수 있게 한다.
  private static func failedContent() -> UNMutableNotificationContent {
    let content = UNMutableNotificationContent()
    content.title = HeartbeatStore.text("self_care_ok_failed_title", fallback: "Anbu")
    content.body = HeartbeatStore.text("self_care_ok_failed_body", fallback: "")
    content.categoryIdentifier = HeartbeatStore.selfCareCategoryId
    content.userInfo = ["type": type]
    return content
  }

  /// 소리는 내지 않는다 — 방금 본인이 누른 결과다.
  private static func show(
    _ content: UNMutableNotificationContent?, identifier: String, done: @escaping () -> Void
  ) {
    guard let content = content else { done(); return }
    let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
    UNUserNotificationCenter.current().add(request) { error in
      if let error = error { HeartbeatStore.log("self-care ok 알림 실패: \(error.localizedDescription)") }
      DispatchQueue.main.async { done() }
    }
  }

  // MARK: - 서버

  /// (HTTP 코드 — 통신 실패는 -1, 서버가 내려준 결과 문구)
  private static func confirm(_ done: @escaping (Int, String?) -> Void) {
    guard let store = HeartbeatStore.load() else { done(-1, nil); return }
    var body: [String: Any] = [:]
    let locale = HeartbeatStore.text("locale", fallback: "")
    if !locale.isEmpty { body["locale"] = locale }
    post(store, "/api/v1/self-care/confirm", body, timeout: confirmTimeout) { code, data in
      let json = data.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
      let message = json?["message"] as? String
      done(code, (message ?? "").isEmpty ? nil : message)
    }
  }

  /// 확장의 정시 전송과 같은 조건·표시·잠금을 쓴다. 사람이 직접 누른 것이므로 `suspicious`는 언제나 false.
  private static func sendHeartbeatIfNeeded(_ done: @escaping () -> Void) {
    guard let store = HeartbeatStore.load(), store.isSubject,
          store.lastSentDate != HeartbeatStore.today(),
          HeartbeatStore.scheduledTimePassed(hour: store.hour, minute: store.minute),
          HeartbeatStore.tryAcquireSendLock()
    else { done(); return }

    todaySteps { steps in
      var body: [String: Any] = [
        "device_id": store.deviceId,
        "timestamp": ISO8601DateFormatter().string(from: Date()),
        "scheduled_key": store.scheduledKey,
        "timezone": TimeZone.current.identifier,
        "suspicious": false,
      ]
      if let steps = steps { body["steps_delta"] = steps }
      UIDevice.current.isBatteryMonitoringEnabled = true
      let level = UIDevice.current.batteryLevel
      if level >= 0 { body["battery_level"] = Int((level * 100).rounded()) }

      post(store, "/api/v1/heartbeat", body, timeout: heartbeatTimeout) { code, _ in
        HeartbeatStore.releaseSendLock()
        HeartbeatStore.log("self-care ok heartbeat http=\(code)")
        if (200...299).contains(code) {
          HeartbeatStore.markSent(scheduledKey: store.scheduledKey)
          HeartbeatStore.clearTodayOfflineFallback()
          HeartbeatStore.clearPastDeliveredOfflineFallbacks()
          HeartbeatStore.rearmOfflineFallback(hour: store.hour, minute: store.minute)
          SharedStore.importFromExtension()
        }
        done()
      }
    }
  }

  private static let pedometer = CMPedometer() // 강한 참조가 있어야 답이 온다

  /// 오늘 0시부터 지금까지. 3초 안에 답이 없으면 걸음수 없이 보낸다.
  private static func todaySteps(_ done: @escaping (Int?) -> Void) {
    guard CMPedometer.isStepCountingAvailable() else { done(nil); return }
    var finished = false
    let complete: (Int?) -> Void = { value in
      DispatchQueue.main.async {
        guard !finished else { return }
        finished = true
        done(value)
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + stepTimeout) { complete(nil) }
    pedometer.queryPedometerData(from: Calendar.current.startOfDay(for: Date()), to: Date()) { data, _ in
      complete(data?.numberOfSteps.intValue)
    }
  }

  private static func post(
    _ store: HeartbeatStore, _ path: String, _ body: [String: Any], timeout: TimeInterval,
    done: @escaping (Int, Data?) -> Void
  ) {
    guard let url = URL(string: store.apiBase + path) else { done(-1, nil); return }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer " + store.deviceToken, forHTTPHeaderField: "Authorization")
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = timeout
    config.timeoutIntervalForResource = timeout
    URLSession(configuration: config).dataTask(with: request) { data, response, _ in
      DispatchQueue.main.async { done((response as? HTTPURLResponse)?.statusCode ?? -1, data) }
    }.resume()
  }
}
