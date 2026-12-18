import CoreMotion
import Foundation
import Security
import UserNotifications

/// 앱과 확장이 **함께 컴파일하는** 공유 저장소.
///
/// ⚠️ 이 파일은 Runner 타겟과 HeartbeatNSE 타겟 **양쪽에 포함**된다.
/// 키 목록을 두 벌로 나누면 한쪽만 고쳤을 때 조용히 어긋나고, 그 증상은
/// "확장이 아무것도 못 읽는다"로 나타나 원인 추적이 어렵다.
struct HeartbeatStore {

    /// ⚠️ 앱·확장 양쪽 entitlement의 App Group과 정확히 일치해야 한다.
    static let appGroupId = "group.kr.co.anbucheck.live"

    enum K {
        // 앱 → 확장
        static let deviceToken = "hb_device_token"
        static let deviceId    = "hb_device_id"
        static let apiBase     = "hb_api_base"
        static let hour        = "hb_hour"
        static let minute      = "hb_minute"
        static let lastDate    = "hb_last_date"
        /// 이 기기가 **안부를 보내는 쪽**인가(G+S 또는 순수 대상자).
        /// 순수 보호자는 false — 확장이 이 기기로 heartbeat를 보내면 안 된다.
        static let isSubject   = "hb_is_subject"
        /// 앱이 마지막으로 포그라운드에 뜬 날짜(yyyy-MM-dd). 계측 ① — §18.3
        static let appFgDate   = "hb_app_fg_date"
        static let textPrefix  = "hb_text_"      // 번역 문구 (백그라운드 캐시 패턴)

        // 확장 → 앱
        static let sentDate = "nse_sent_date"
        static let sentTime = "nse_sent_time"
        static let sentKey  = "nse_sent_key"
        static let lastLog  = "nse_last_log"
        /// 회복 전송을 마지막으로 보낸 날짜(yyyy-MM-dd). **하루 1회 제한용.**
        /// ⚠️ Dart의 `last_recovery_date`와는 **조율되지 않는다**(의도).
        /// 같은 날 앱과 확장이 각각 `recovery_<날짜>`를 보낼 수 있으나 무해하다 —
        /// 서버가 `ON CONFLICT DO NOTHING`으로 dedup하고, 두 번째 전송은 이미
        /// 해소할 경고가 없어 아무 일도 일어나지 않는다.
        static let recoveryDate = "nse_recovery_date"
        /// 최근 N건 롤링 기록. 케이블을 계속 물고 있지 않아도 며칠치를 몰아 읽기 위함.
        static let logRing  = "nse_log_ring"
        static let inflight = "nse_inflight"
        /// 마지막 안부 응답의 `blocked` — 구독이 끝나 안부 보내기가 멈췄는가(서버 `services/send_gate.py`).
        /// 확장이 자기 응답으로 적고 같은 실행에서 읽는다. 전송은 성공이라 `markSent`는 그대로 하고,
        /// "전달 완료" 대신 멈춤 안내(`nse_paused_*`)를 띄운다.
        static let sendBlocked = "nse_send_blocked"
    }

    /// 마지막 안부 응답이 "멈춤"이었는가.
    static var sendBlocked: Bool {
        get { group?.bool(forKey: K.sendBlocked) ?? false }
        set { group?.set(newValue, forKey: K.sendBlocked) }
    }

    /// 나를 위한 안부 — 매일 묻는 알림의 버튼 묶음. 앱이 등록하고(`SharedStore`) 확장이 알림에 단다.
    static let selfCareCategoryId = "anbu_self_care"

    /// 오프라인 폴백 알림 식별자 접두어. 날짜별 **단발** 요청이라
    /// 확장이 "그날치만" 제거할 수 있다(반복 요청이면 제거 시 이후가 전부 사라진다).
    static let offlineIdPrefix = "anbu_offline_"
    /// 푸시가 도착했어야 할 시각으로부터 이만큼 뒤에 발화 — 그 사이 확장이 지운다.
    ///
    /// ⚠️ **15분이었다가 45분으로 늘렸다(2026-08-27). 되돌리지 말 것.**
    /// 로컬 알림은 예약시각에 **정확히** 발화하는데, 원격 푸시는 기기가 깨어날 때까지
    /// 보관됐다 전달된다(실측 지연 +9분·+15분·+19분). 이 비대칭 때문에 15분은 경계선
    /// 위였고, 08-27에는 전송 성공(06:14:51)과 폴백 발화(06:15:00)가 **9초** 차이였다.
    /// 45분이면 관측 상한의 2배 이상이면서 보호자 미수신 경고(+2h)까지 75분이 남아,
    /// 대상자가 스스로 고칠 창이 실질적으로 확보된다.
    static let offlineDelayMinutes = 45
    /// 재무장 창. 한 번의 실패로 최후 보루가 죽지 않도록 롤링으로 채운다.
    static let offlineRollingDays = 7

    static var group: UserDefaults? { UserDefaults(suiteName: appGroupId) }

    // MARK: - 값

    let deviceToken: String
    let deviceId: String
    let apiBase: String
    let hour: Int
    let minute: Int
    let lastSentDate: String
    /// 안부를 보내는 쪽인가. **순수 보호자면 false** — 피기백이 오발동하면
    /// 보호자 기기가 자기 heartbeat를 보내게 된다(§16).
    let isSubject: Bool
    /// 앱이 마지막으로 포그라운드에 뜬 날짜. 계측 ① — 오늘이면 사용자가 앱을 열었다.
    let appFgDate: String

    /// 자동 heartbeat의 idempotency key — 서버 계약상 "YYYY-MM-DD_HH:mm"
    var scheduledKey: String {
        String(format: "%@_%02d:%02d", HeartbeatStore.today(), hour, minute)
    }

    /// 회복 전송(살아있음 신호)의 키 — 서버 계약상 "recovery_YYYY-MM-DD".
    /// 정시 키와 형식이 달라 서버가 **당일 안부 확인으로 세지 않고**,
    /// `last_seen`·`steps_delta`도 밀지 않는다 → 그날 정시 트리거가 그대로 발사된다.
    var recoveryKey: String { "recovery_" + HeartbeatStore.today() }

    /// **어제가 미전송이었는가** — 지난 걸음수 백필 대상 판정.
    ///
    /// `lastSentDate`가 어제보다 이전이면 어제는 안부가 나가지 않은 날이다.
    /// ⚠️ **`markSent` 전에 캡처해야 한다** — 오늘 전송이 성공하면 `lastSentDate`가
    /// 오늘로 바뀌어 이 판정이 깨진다.
    ///
    /// ⚠️ 빈 값이면 false(재설치 직후를 미전송으로 읽지 않는다).
    var yesterdayMissed: Bool {
        guard !lastSentDate.isEmpty else { return false }
        return lastSentDate < HeartbeatStore.yesterday()
    }

    /// 어제 몫의 백필 키 — 서버가 "지난 기록 보정"으로 분류한다(`키 날짜 < 도착일`).
    var yesterdayKey: String {
        String(format: "%@_%02d:%02d", HeartbeatStore.yesterday(), hour, minute)
    }

    /// 마지막 전송이 **오늘도 어제도 아닌** 2일 이상 미전송 갭인가.
    ///
    /// 안드로이드 `_isRecoveryPending`과 같은 판정이다. 어제 보냈으면(=하루치만
    /// 비었으면) 회복 전송을 하지 않는다 — 그 정도는 그날 정시 전송이 메운다.
    ///
    /// ⚠️ **빈 값이면 false다.** 재설치 직후에는 이 값이 없는데, 그걸 갭으로 읽으면
    /// 첫 설치가 곧바로 회복 전송을 하게 된다. 안드로이드도 `lastDate.isNotEmpty`를
    /// 요구한다.
    var hasMultiDayGap: Bool {
        guard !lastSentDate.isEmpty else { return false }
        return lastSentDate != HeartbeatStore.today() && lastSentDate != HeartbeatStore.yesterday()
    }

    static func load() -> HeartbeatStore? {
        guard let g = group,
              let token = g.string(forKey: K.deviceToken), !token.isEmpty,
              let devId = g.string(forKey: K.deviceId), !devId.isEmpty,
              let base = g.string(forKey: K.apiBase), !base.isEmpty
        else { return nil }

        return HeartbeatStore(
            deviceToken: token,
            deviceId: devId,
            apiBase: base,
            hour: g.object(forKey: K.hour) as? Int ?? 18,
            minute: g.object(forKey: K.minute) as? Int ?? 0,
            lastSentDate: g.string(forKey: K.lastDate) ?? "",
            // ⚠️ 기본값 false. 값이 없으면 **보내지 않는 쪽**으로 떨어져야 안전하다 —
            // 잘못 보내는 것(보호자가 대상자처럼 기록됨)이 안 보내는 것보다 나쁘다.
            isSubject: g.bool(forKey: K.isSubject),
            appFgDate: g.string(forKey: K.appFgDate) ?? ""
        )
    }

    // MARK: - 날짜/문구/로그

    static func today() -> String { dayFormatter.string(from: Date()) }

    static func yesterday() -> String {
        guard let d = Calendar.current.date(byAdding: .day, value: -1, to: Date()) else { return "" }
        return dayFormatter.string(from: d)
    }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    /// 확장은 GetX 번역을 쓸 수 없다. 앱이 포그라운드에서 캐시해 둔 문구를 읽는다
    /// (안드로이드 백그라운드 isolate가 쓰는 NotificationTextCache와 같은 패턴).
    static func text(_ key: String, fallback: String) -> String {
        guard let v = group?.string(forKey: K.textPrefix + key), !v.isEmpty else { return fallback }
        return v
    }

    /// 확장 실행 1건을 기록한다.
    ///
    /// ⚠️ **롤링으로 남기는 이유**: `idevicesyslog`는 USB가 있어야 실시간으로 읽히는데,
    /// 며칠짜리 관측에 케이블을 계속 물고 있을 수는 없다. 최근 `logRingSize`건을
    /// 보관해 두면 나중에 한 번 연결해 앱을 열었을 때 몰아서 읽을 수 있다
    /// (`AppDelegate`가 실행 시 전부 출력한다).
    static let logRingSize = 12

    /// 움직임 조회가 끝날 때까지 매니저를 살려두기 위한 강한 참조(§18.11 주석 참조).
    private static var motionManager: CMMotionActivityManager?

    static func log(_ message: String) {
        NSLog("[HeartbeatNSE] %@", message)

        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss"
        let line = "\(f.string(from: Date())) \(message)"

        guard let g = group else { return }
        g.set(line, forKey: K.lastLog)   // 기존 단건 키도 유지(하위 호환)

        var ring = g.stringArray(forKey: K.logRing) ?? []
        ring.append(line)
        if ring.count > logRingSize { ring.removeFirst(ring.count - logRingSize) }
        g.set(ring, forKey: K.logRing)
    }

    // MARK: - 확장 → 앱 마커

    /// 전송 성공을 App Group에 남긴다. 앱은 다음 진입 시 이걸 흡수해
    /// `last_heartbeat_date`에 반영하고, 기존 가드로 중복 전송을 건너뛴다.
    static func markSent(scheduledKey: String) {
        guard let g = group else { return }
        let now = Date()
        let t = DateFormatter()
        t.dateFormat = "HH:mm"
        t.locale = Locale(identifier: "en_US_POSIX")

        g.set(today(), forKey: K.sentDate)
        g.set(t.string(from: now), forKey: K.sentTime)
        g.set(scheduledKey, forKey: K.sentKey)
        // 확장 자신도 같은 값을 보고 판단하므로 즉시 갱신한다(같은 날 재발송 차단)
        g.set(today(), forKey: K.lastDate)
    }

    /// 회복 전송을 오늘 이미 보냈는가. 하루 1회로 제한한다 —
    /// 갭이 이어지는 동안 보호자 알림이 여러 건 도착하면 매번 보내게 되고,
    /// 그건 서버에 같은 의미의 행을 쌓을 뿐이다.
    static func recoverySentToday() -> Bool {
        group?.string(forKey: K.recoveryDate) == today()
    }

    /// ⚠️ **`K.lastDate`는 건드리지 않는다.** 회복 전송은 정시 슬롯을 소비하지
    /// 않으므로, 여기서 `lastDate`를 오늘로 찍으면 그날 예약시각 전송이 `already-sent`로
    /// 스킵되어 **걸음수가 통째로 사라진다.** 안드로이드 `_executeRecovery`도
    /// `lastRecoveryDate`만 저장하고 `lastHeartbeatDate`는 그대로 둔다.
    static func markRecoverySent() {
        group?.set(today(), forKey: K.recoveryDate)
    }

    // MARK: - 오프라인 폴백 알림

    /// 확장 인스턴스 간 **중복 전송 방지** 마커. 잡으면 true.
    ///
    /// ⚠️ 피기백(§14.3)이 들어가면서 필요해졌다. 보호자 알림 여러 건이 거의 동시에
    /// 도착하면 확장이 **병렬로 여러 개** 뜨고, 각자 "오늘 미전송"으로 보고 동시에
    /// 전송할 수 있다. iOS 확장에는 안드로이드의 SQLite UNIQUE 같은 **원자 락이 없다** —
    /// UserDefaults는 CAS가 아니라 read→write 사이 틈이 남는다. 완벽하지 않지만
    /// 실제로 문제가 되는 "수백 ms 간격 병렬 기동"은 이걸로 막힌다.
    ///
    /// 서버의 `is_first_today` 판정이 `auto_report` 중복 푸시까지는 막아주지만,
    /// `heartbeat_logs`에 행이 둘 생기는 것은 막지 못한다.
    static func tryAcquireSendLock(ttl: TimeInterval = 30) -> Bool {
        guard let g = group else { return true }  // 못 읽으면 전송을 막지 않는다
        let now = Date().timeIntervalSince1970
        let prev = g.double(forKey: K.inflight)
        if prev > 0, now - prev < ttl { return false }  // 다른 인스턴스가 진행 중
        g.set(now, forKey: K.inflight)
        return true
    }

    static func releaseSendLock() {
        group?.removeObject(forKey: K.inflight)
    }

    // MARK: - 계측 프로브 (판정에는 아직 쓰지 않는다 — 로그 전용)

    /// 기기가 **지금 잠금 해제 상태**인가. 판별 불가면 nil.
    ///
    /// ⚠️ **왜 "화면 켜짐"이 아니라 "잠금 해제"인가.**
    /// 안드로이드는 `PowerManager.isInteractive()`(화면 켜짐)를 쓰는데, 알림 하나로
    /// 화면이 켜져도 참이 된다 — **사람이 아무것도 하지 않아도 활동 있음으로 구제된다.**
    /// 잠금 해제는 Face ID(주시 필요) 또는 암호 입력을 요구하므로 **살아 있는 사람이
    /// 의도적으로 조작했다는 증거**다. 신호로서 더 강하다.
    ///
    /// ⚠️ **방향이 비대칭이다.** 해제됨 = 사람이 조작했다(강함). 잠금 = "지금 안 만지고
    /// 있다"일 뿐이고 30분 전에 썼는지는 알 수 없다(약함). 그래서 판정에 넣을 때는
    /// **`suspicious=false`를 만드는 구제 조건으로만** 써야 한다.
    ///
    /// 원리: `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` 항목은 기기가 잠겨 있으면
    /// 접근이 거부된다(`errSecInteractionNotAllowed` = -25308). 확장에서도 동작하며
    /// 앱이 미리 심어줄 필요가 없다 — 확장이 자기 access group에 직접 쓰고 읽는다
    /// (키체인 공유 entitlement 불필요).
    static func deviceUnlocked() -> Bool? {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "kr.co.anbucheck.lockprobe",
            kSecAttrAccount as String: "probe",
        ]

        var read = base
        read[kSecReturnData as String] = true
        var out: CFTypeRef?
        switch SecItemCopyMatching(read as CFDictionary, &out) {
        case errSecSuccess:
            return true
        case errSecInteractionNotAllowed:
            return false
        case errSecItemNotFound:
            // 최초 1회. 쓰기 성공 자체가 해제 상태의 증거다.
            var add = base
            add[kSecValueData as String] = Data([1])
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            switch SecItemAdd(add as CFDictionary, nil) {
            case errSecSuccess: return true
            case errSecInteractionNotAllowed: return false
            default: return nil
            }
        default:
            return nil
        }
    }

    /// 움직임 이력 요약. `(오늘 전체, 최근 15분)` 두 문자열을 돌려준다.
    ///
    /// 계측 ③ — 잠금 프로브(순간)와 포그라운드 마커(앱 한정)가 놓치는 자리를 메운다.
    /// `CMMotionActivityManager`는 **최근 7일을 소급 조회**하므로, 확장이 예약시각에
    /// 한 번 도는 것만으로 하루 전체의 이동을 볼 수 있다(확장 가용성은 2026-08-31 실측 확인).
    ///
    /// ⚠️ **두 창을 함께 재는 이유.** 쓰임이 다르다.
    ///   · 오늘 전체 → "하루 종일 이동이 없었다"  = suspicious 의 근거
    ///   · 최근 15분 → "지금 활동 중이다"          = 즉시 구제의 근거
    /// 어느 쪽이 유용한지는 분포를 봐야 알 수 있어 **둘 다 남긴다**. 조회는 한 번만 하고
    /// 같은 배열에서 걸러낸다.
    ///
    /// ⚠️ **신뢰도를 함께 남긴다.** `CMMotionActivity.confidence`는 low/medium/high인데,
    /// 낮은 신뢰도의 `walking` 하나로도 "이동함"이 되어 **거짓 구제**가 될 수 있다.
    /// 판정에 쓰기 전에 신뢰도 분포를 봐야 한다.
    ///
    /// ⚠️ 걸음수와 다른 것을 잰다. 걸음이 0이어도 차량 이동이 잡히므로 거동이 불편한
    /// 대상자를 구제할 여지가 있다. 반대로 **폰을 집어 드는 것은 이동이 아니다** —
    /// 이건 보행·달리기·자전거·차량 분류기이지 "폰을 만졌는가"가 아니다.
    static func motionSummary(_ done: @escaping (String, String) -> Void) {
        guard CMMotionActivityManager.isActivityAvailable() else { done("?", "?"); return }
        let now = Date()
        let dayStart = Calendar.current.startOfDay(for: now)
        let cutoff = now.addingTimeInterval(-15 * 60)

        let mgr = CMMotionActivityManager()
        motionManager = mgr
        var finished = false
        let complete: (String, String) -> Void = { a, b in
            guard !finished else { return }
            finished = true
            motionManager = nil
            done(a, b)
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + 3.0) { complete("?", "?") }

        mgr.queryActivityStarting(from: dayStart, to: now, to: .main) { acts, _ in
            guard let acts = acts else { complete("?", "?"); return }

            func summarize(_ list: [CMMotionActivity]) -> String {
                var kinds: [String] = []
                var best = -1
                for a in list {
                    var hit = false
                    if a.walking { kinds.append("walk"); hit = true }
                    if a.running { kinds.append("run"); hit = true }
                    if a.cycling { kinds.append("cycle"); hit = true }
                    if a.automotive { kinds.append("auto"); hit = true }
                    if hit { best = max(best, a.confidence.rawValue) }
                }
                guard !kinds.isEmpty else { return "N" }
                let conf = ["low", "med", "high"]
                let c = (best >= 0 && best < conf.count) ? conf[best] : "?"
                // 종류 중복 제거(순서 유지)
                var seen = Set<String>()
                let uniq = kinds.filter { seen.insert($0).inserted }
                return "Y(\(uniq.joined(separator: "+")),\(c))"
            }

            // 최근 15분: cutoff 이후 항목 + 그 직전 항목(구간이 이어지고 있을 수 있다)
            var recent = acts.filter { $0.startDate >= cutoff }
            if let prior = acts.last(where: { $0.startDate < cutoff }) { recent.append(prior) }

            complete(summarize(acts), summarize(recent))
        }
    }

    /// 오늘 예약시각으로부터 몇 분 지났는가(음수면 이전).
    ///
    /// 트리거 푸시는 예약시각 정각에 발사되므로 이 값이 곧 **APNs 도착 지연**이다.
    /// 기기가 깨어 있으면 짧고, 딥 슬립이면 길다(실측 +2분54초 ~ +14분50초).
    /// ⚠️ 피기백 푸시는 예약시각과 무관한 시각에 오므로 이 값에 의미가 없다.
    static func minutesSinceScheduled(hour: Int, minute: Int) -> Int? {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        guard let scheduled = cal.date(from: comps) else { return nil }
        return Int(Date().timeIntervalSince(scheduled) / 60.0)
    }

    /// 지금이 **오늘의** 예약시각을 지났는가.
    ///
    /// ⚠️ **자정을 넘겨 배달된 어제 트리거를 걸러내기 위한 것이다.**
    /// APNs는 기기가 깨어날 때까지 푸시를 보관하므로, 어제 18:00 트리거가 오늘 08:00에
    /// 배달될 수 있다. 그때 그냥 전송하면 `scheduled_key`가 `오늘_18:00`이 되어 서버가
    /// **오늘의 안부로 귀속**시키고, 그러면 오늘 18:00 트리거는 `last_seen`이 오늘이라
    /// 발사되지 않는다 → **그날 걸음수가 08시까지만** 기록된다.
    /// (안드로이드가 `heartbeatPayloadIsFromToday`로 막아둔 것과 같은 종류의 문제다.)
    ///
    /// 예약시각을 **지난 뒤의** 늦은 배달은 그대로 통과시킨다 — 그건 오늘 몫이 맞고,
    /// 늦게라도 보내는 것이 이 계층의 목적이다.
    static func scheduledTimePassed(hour: Int, minute: Int) -> Bool {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        guard let scheduled = cal.date(from: comps) else { return true }  // 못 구하면 기존 동작
        return Date() >= scheduled
    }

    /// 오늘치 오프라인 폴백을 pending에서 제거한다.
    ///
    /// **이 제거가 이 설계의 핵심이다.** iOS 로컬 알림은 "망이 없을 때만 뜨게" 만들 수
    /// 없다 — 앱이 죽어 있어 조건을 판단할 주체가 없다. 그래서 조건을 뒤집는다:
    /// 무조건 심어두고, **푸시가 도착하면(=망이 있으면) 확장이 지운다.**
    /// 망이 없으면 푸시가 안 오고 확장도 안 돌아 알림이 그대로 발화한다.
    static func clearTodayOfflineFallback() {
        let center = UNUserNotificationCenter.current()
        let id = offlineIdPrefix + today()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        // ⚠️ **표시된 것도 함께 지운다.** pending만 지우면, 폴백이 **이미 발화한 뒤**
        // 늦게 안부가 전달된 경우(재시도 성공·통신 복구 등) "누르지 않으면 오늘의 안부가
        // 전달되지 않습니다"가 트레이에 그대로 남아 **사실과 다른 안내**를 하게 된다.
        // 2026-08-23 실측: 06:15 폴백 발화 → 06:49 전송 성공 → 알림이 계속 남아 있었다.
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// **지난 날짜의** 이미 표시된 오프라인 폴백을 트레이에서 지운다 (2026-09-16 추가).
    ///
    /// `clearTodayOfflineFallback`은 오늘 ID 하나만 지워서, 어제 발화한 폴백이
    /// 오늘 전송이 성공해도 앱을 열 때까지 남았다. 2026-09-16 실측: 09-15 19:45 발화
    /// → 09-16 00:32 회복 전송 성공 → "안부를 아직 전하지 못했습니다"가 계속 남음.
    ///
    /// ⚠️ **delivered만 지운다. pending은 절대 건드리지 말 것.** 지난 날짜의 pending은
    /// 존재할 수 없지만, 호출부가 이 함수를 "폴백 정리"로 오해해 pending 제거를 더하면
    /// 오늘치 폴백까지 사라져 망이 없는 날 알릴 수단이 없어진다(§2.5.2 불변 규칙).
    ///
    /// ⚠️ **오늘 ID는 포함하지 않는다.** 회복 전송도 이 함수를 부르는데, 오늘 안부는
    /// 아직 안 나갔으므로 오늘치 폴백은 표시돼 있어도 사실이다.
    ///
    /// 범위가 롤링 일수와 같은 이유: 폴백은 마지막 확장/앱 실행 시점부터 최대 7일치만
    /// 심겨 있으므로, 그보다 오래된 날짜의 폴백은 애초에 발화할 수 없다.
    /// 안부 보내기가 멈췄을 때만 — 지난 7일·앞으로 7일치 오프라인 폴백을 예약·표시 모두 지운다.
    /// 식별자를 하나하나 지정한다(`removeAllPendingNotificationRequests` 금지 — 다른 예약까지 사라진다).
    static func clearAllOfflineFallbacks() {
        let cal = Calendar.current
        let now = Date()
        let ids: [String] = (-offlineRollingDays...offlineRollingDays).compactMap { off in
            guard let day = cal.date(byAdding: .day, value: off, to: now) else { return nil }
            return offlineIdPrefix + dayFormatter.string(from: day)
        }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ids)
        center.removeDeliveredNotifications(withIdentifiers: ids)
    }

    static func clearPastDeliveredOfflineFallbacks() {
        let cal = Calendar.current
        let now = Date()
        let ids: [String] = (1...offlineRollingDays).compactMap { back in
            guard let day = cal.date(byAdding: .day, value: -back, to: now) else { return nil }
            return offlineIdPrefix + dayFormatter.string(from: day)
        }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    /// 푸시가 **보관됐다가 뒤늦게 배달됐는가** — 서버가 `data.sent_at`(UTC epoch 초)을 싣는다.
    ///
    /// ⚠️ 임계값이 30분인 이유: 이 판정이 틀리면 **제때 온 경고가 전송을 기다리느라
    /// 늦게 뜬다.** 기기 시계 오차와 온라인 배달 지터(실측 +2초)를 넉넉히 흡수해야 한다.
    /// 고치려는 경우(오프라인 동안 보관)는 실측 수 시간이라 30분으로도 전부 잡힌다.
    /// 줄여서 얻는 것이 없다.
    ///
    /// 필드가 없거나(구버전 서버) 파싱이 안 되면 **false** — 즉시 통과(현행 동작)로 떨어진다.
    static let lateDeliveryThreshold: TimeInterval = 30 * 60

    static func arrivedLate(_ userInfo: [AnyHashable: Any]) -> Bool {
        guard let raw = userInfo["sent_at"] else { return false }
        let sentAt: Double?
        if let s = raw as? String { sentAt = Double(s) }
        else if let n = raw as? NSNumber { sentAt = n.doubleValue }
        else { sentAt = nil }
        guard let t = sentAt, t > 0 else { return false }
        return Date().timeIntervalSince1970 - t >= lateDeliveryThreshold
    }

    /// 앞으로 N일치 오프라인 폴백을 단발로 채운다(이미 있는 날은 같은 ID로 덮어씀).
    ///
    /// ⚠️ **롤링이 필수다.** 단발 알림 + 매일 재무장 구조는 재무장이 한 번만 실패해도
    /// 최후 보루가 조용히 사라진다 — 안드로이드에서 one-off 재무장 유실로 트리거가
    /// 영구 소실됐던 것과 같은 종류의 위험이다. 7일치를 미리 깔아 한 번의 실패를 흡수한다.
    static func rearmOfflineFallback(hour: Int, minute: Int) {
        // 구독이 끝나 안부 보내기가 멈췄다(2026-12-18) — 서버가 정시 푸시를 보내지 않으므로 심어 두면 매일
        // "아직 전하지 못했습니다"가 뜬다. 심지 않고 남은 것도 지운다. 확장·앱의 모든 재무장이 이 함수를 지나므로 여기
        // 한 곳에서 막는다. 다시 결제하면 서버가 정시 푸시를 다시 보내고, 확장이 그 응답(`blocked: false`)을 적은 뒤
        // 여기를 다시 지나며 평소대로 심는다. ⚠️ 멈춘 사람에게만 적용되는 예외다 — 폴백을 없애는 규칙으로 넓히지 말 것.
        if sendBlocked {
            clearAllOfflineFallbacks()
            return
        }
        let center = UNUserNotificationCenter.current()
        let cal = Calendar.current
        // ⚠️ **오늘 이미 전송됐으면 오늘치는 다시 심지 않는다.**
        // 성공 경로는 clearTodayOfflineFallback() **직후** 이 함수를 부른다. 그런데
        // 전송이 폴백 시각(+15분)보다 이르면 `fire > Date()`가 참이라 방금 지운 오늘치를
        // 같은 ID로 그대로 되살린다 — 그리고 전송이 폴백보다 이른 것이 **정상 성공
        // 케이스**라서 성공할 때마다 발동한다.
        // 2026-08-27 실측: 06:14:51 전송 성공 → 06:15:00 "인터넷 연결 확인" 발화.
        // (8/23에 본 "전송했는데 알림이 남아 있다"도 같은 원인이었고, removeDelivered
        //  추가는 증상만 덮은 것이었다.)
        let sentToday = group?.string(forKey: K.lastDate) == today()
        // ⚠️ 문구는 **원인을 특정하지 않는다.** 이전 문구는 "인터넷이 연결되면…"이라
        // 망 문제를 단정했는데, 실제로는 APNs 슬롯 덮어쓰기(§13.5)나 확장 실패로도 뜬다 —
        // 망이 멀쩡한데 "인터넷 연결 확인"이 뜨는 일이 드물지 않다. 이 알림이 참인 조건은
        // 하나뿐이다: **오늘 안부가 아직 나가지 않았다.** 문구도 그것만 말한다.
        let title = text("offline_alarm_title", fallback: "💗 Your wellness check hasn't been sent yet")
        let body = text(
            "offline_alarm_body",
            fallback: "Please tap this notification once.\nTapping it sends your wellness check to your guardians."
        )

        for offset in 0..<offlineRollingDays {
            if offset == 0 && sentToday { continue }
            guard let day = cal.date(byAdding: .day, value: offset, to: Date()) else { continue }
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = hour
            comps.minute = minute
            guard let base = cal.date(from: comps),
                  let fire = cal.date(byAdding: .minute, value: offlineDelayMinutes, to: base),
                  fire > Date()  // 이미 지난 시각은 심지 않는다
            else { continue }

            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            content.userInfo = ["type": "offline_fallback"]

            let trigger = UNCalendarNotificationTrigger(
                dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire),
                repeats: false
            )
            let id = offlineIdPrefix + dayFormatter.string(from: day)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
