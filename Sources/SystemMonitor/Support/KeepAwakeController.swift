import Combine
import Foundation
import IOKit.pwr_mgt
import UserNotifications

struct AwakeSession {
    let start: Date
    let end: Date?

    init(start: Date, duration: KeepAwakeDuration) {
        self.init(start: start, end: duration == .indefinite ? nil : start.addingTimeInterval(duration.rawValue))
    }

    init(start: Date, end: Date?) {
        self.start = start
        self.end = end
    }

    static func deadline(time: Date, after now: Date, calendar: Calendar = .current) -> Date? {
        var parts = calendar.dateComponents([.hour, .minute], from: time)
        parts.second = 0
        return calendar.nextDate(after: now, matching: parts, matchingPolicy: .nextTime)
    }

    func extended() -> AwakeSession {
        AwakeSession(start: start, end: end?.addingTimeInterval(900))
    }

    func remaining(at date: Date) -> TimeInterval? {
        end.map { max(0, $0.timeIntervalSince(max(start, date))) }
    }

    func fraction(at date: Date) -> Double {
        guard let end, let seconds = remaining(at: date) else { return 1 }
        return end > start ? seconds / end.timeIntervalSince(start) : 0
    }
}

enum BatteryStop: Int, CaseIterable {
    case off = 0, unplugged = 1, ten = 10, twenty = 20, thirty = 30

    var label: String {
        switch self {
        case .off: return L10n.t("Desligada", "Off")
        case .unplugged: return L10n.t("Fora da tomada", "On battery")
        default: return "\(rawValue)%"
        }
    }

    func blocks(percent: Int?, onBattery: Bool) -> Bool {
        guard self != .off, onBattery, let percent else { return false }
        return self == .unplugged || percent <= rawValue
    }
}

final class KeepAwakeController: ObservableObject {
    static let shared = KeepAwakeController()

    @Published private(set) var session: AwakeSession?
    @Published private(set) var computerOnly = UserDefaults.standard.bool(forKey: "awake.computerOnly")
    @Published var protection = BatteryStop(rawValue: UserDefaults.standard.integer(forKey: "awake.battery")) ?? .off {
        didSet {
            UserDefaults.standard.set(protection.rawValue, forKey: "awake.battery")
            checkPower(SystemMetricsEngine.shared.sample)
        }
    }
    @Published private(set) var hasBattery = false
    @Published private(set) var message: String?
    var isActive: Bool { session != nil }
    var title: String {
        computerOnly ? L10n.t("Manter Mac ativo", "Keep Mac awake") : L10n.t("Manter tela ativa", "Keep screen awake")
    }

    private var assertionID: IOPMAssertionID = 0
    private var autoDisableTimer: Timer?
    private var powerObserver: AnyCancellable?

    private init() {
        powerObserver = SystemMetricsEngine.shared.$sample.sink { [weak self] sample in
            self?.checkPower(sample)
        }
    }

    private func checkPower(_ sample: MetricSample) {
        let present = sample.batteryPercent != nil
        if hasBattery != present { hasBattery = present }
        if protection.blocks(percent: sample.batteryPercent, onBattery: sample.onBattery) {
            if isActive { disable() }
            if message == nil { message = L10n.t("Proteção da bateria ativa", "Battery protection active") }
        } else if message != nil && !failed {
            message = nil
        }
    }

    private var failed = false

    func toggle() {
        if isActive { disable() } else { begin(AppSettings.shared.keepAwakeDuration) }
    }

    func begin(_ duration: KeepAwakeDuration) {
        start(AwakeSession(start: Date(), duration: duration))
    }

    func until(_ end: Date) {
        start(AwakeSession(start: Date(), end: end))
    }

    func extend() {
        guard let session, let end = session.end, end > Date() else { return }
        schedule(session.extended())
    }

    func resumeForUpdate(start: Date) {
        let session = AwakeSession(start: start, duration: AppSettings.shared.keepAwakeDuration)
        guard start <= Date(), let end = session.end, end > Date() else { return }
        self.start(session)
    }

    func setComputerOnly(_ value: Bool) {
        guard value != computerOnly else { return }
        guard !isActive || acquire(computerOnly: value) else { return }
        computerOnly = value
        UserDefaults.standard.set(value, forKey: "awake.computerOnly")
    }

    private func start(_ next: AwakeSession) {
        if let end = next.end, end <= Date() { return }
        failed = false
        message = nil
        checkPower(SystemMetricsEngine.shared.sample)
        guard message == nil, isActive || acquire(computerOnly: computerOnly) else { return }
        schedule(next)
    }

    private func acquire(computerOnly: Bool) -> Bool {
        var id: IOPMAssertionID = 0
        let type = computerOnly ? kIOPMAssertionTypePreventUserIdleSystemSleep : kIOPMAssertionTypePreventUserIdleDisplaySleep
        let reason = computerOnly ? "Mac usage — keep Mac awake" : "Mac usage — keep screen awake"
        guard IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                          reason as CFString, &id) == kIOReturnSuccess else {
            failed = true
            message = L10n.t("Não foi possível ativar o modo", "Could not activate mode")
            return false
        }
        if isActive { IOPMAssertionRelease(assertionID) }
        assertionID = id
        failed = false
        message = nil
        return true
    }

    private func disable() {
        guard isActive else { return }
        autoDisableTimer?.invalidate()
        autoDisableTimer = nil
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        session = nil
    }

    private func schedule(_ next: AwakeSession) {
        autoDisableTimer?.invalidate()
        autoDisableTimer = nil
        session = next
        guard let end = next.end else { return }
        let timer = Timer(fire: end, interval: 0, repeats: false) { [weak self] _ in
            self?.disable()
            self?.notifyExpired()
        }
        autoDisableTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func notifyExpired() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Mac usage"
            content.body = L10n.t("A sessão terminou. O Mac voltou aos ajustes de energia.", "Session ended. Your usual energy settings apply again.")
            let request = UNNotificationRequest(identifier: "keep-awake-expired", content: content, trigger: nil)
            center.add(request)
        }
    }
}
