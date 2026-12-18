import Combine
import Foundation
import IOKit.pwr_mgt
import UserNotifications

struct AwakeSession {
    let start: Date
    let duration: KeepAwakeDuration

    var end: Date? {
        duration == .indefinite ? nil : start.addingTimeInterval(duration.rawValue)
    }

    func remaining(at date: Date) -> TimeInterval? {
        end.map { min(duration.rawValue, max(0, $0.timeIntervalSince(date))) }
    }

    func fraction(at date: Date) -> Double {
        guard let seconds = remaining(at: date) else { return 1 }
        return seconds / duration.rawValue
    }
}

/// Prevents the display from sleeping due to inactivity — the same public
/// IOKit power-management assertion Caffeine/Amphetamine use (no private
/// APIs, no entitlements). Deliberately not persisted across launches: like
/// the original Caffeine, it resets to off when the app restarts instead of
/// silently holding an assertion left over from a previous session.
///
/// Auto-disables after the duration configured in Settings — indefinite is
/// its own case, not a magic number, so there's no risk of "0 minutes"
/// silently meaning "forever" somewhere down the line.
final class KeepAwakeController: ObservableObject {
    static let shared = KeepAwakeController()

    @Published private(set) var session: AwakeSession?
    var isActive: Bool { session != nil }
    private var assertionID: IOPMAssertionID = 0
    private var autoDisableTimer: Timer?
    private var durationObserver: AnyCancellable?

    private init() {
        // Picking a new duration while already active reschedules the
        // running countdown from the original activation moment — without
        // this, the tooltip/panel showed the remaining time implied by the
        // new duration while the timer still fired at the old one. The sink
        // gets the new value as its payload ($-publishers emit at willSet,
        // when the property itself still holds the old duration).
        durationObserver = AppSettings.shared.$keepAwakeDuration
            .dropFirst()
            .sink { [weak self] newDuration in
                guard let self, let session = self.session else { return }
                self.schedule(AwakeSession(start: session.start, duration: newDuration))
            }
    }

    func toggle() {
        isActive ? disable() : enable()
    }

    // Only an explicit update launch can carry over a timed session.
    // Ordinary launches still start with the display assertion off.
    func resumeForUpdate(start: Date) {
        let session = AwakeSession(start: start, duration: AppSettings.shared.keepAwakeDuration)
        let now = Date()
        guard start <= now, let end = session.end, end > now else { return }
        enable(start: start)
    }

    private func enable(start: Date = Date()) {
        guard !isActive else { return }
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            // Shows up in `pmset -g assertions`, so it follows the app's
            // language like every other user-visible string.
            L10n.t("Mac usage — manter tela acesa", "Mac usage — keep the screen awake") as CFString,
            &id
        )
        guard result == kIOReturnSuccess else {
            NSLog("KeepAwakeController: failed to create assertion (\(result))")
            return
        }
        assertionID = id
        schedule(AwakeSession(start: start, duration: AppSettings.shared.keepAwakeDuration))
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
        guard let remaining = next.remaining(at: Date()) else { return }
        // Switching to a duration the activation has already outlived just
        // turns it off now — quietly, since the user is mid-interaction.
        guard remaining > 0 else {
            disable()
            return
        }
        let timer = Timer(timeInterval: remaining, repeats: false) { [weak self] _ in
            self?.disable()
            self?.notifyExpired()
        }
        autoDisableTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// Only the timer firing calls this — a manual toggle-off is something
    /// the user just did themselves and doesn't need announcing back to
    /// them. Authorization is requested lazily, at the point a notification
    /// is actually needed; macOS only prompts once per install, so this is
    /// safe to call every time. A denied/undetermined authorization just
    /// means no notification shows — never a crash or a repeated prompt.
    private func notifyExpired() {
        // UNUserNotificationCenter needs a real bundle identifier — calling
        // it from the unbundled debug binary (`swift build && .build/debug/SystemMonitor`,
        // used for quick iteration) has none, so skip rather than risk a
        // runtime fault there. The packaged `Mac usage.app` always has one.
        guard Bundle.main.bundleIdentifier != nil else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "Mac usage"
            content.body = L10n.t(
                "Tela liberada — o tempo de manter tela ativa acabou.",
                "Screen released — the keep-awake time is up."
            )
            let request = UNNotificationRequest(identifier: "keep-awake-expired", content: content, trigger: nil)
            center.add(request)
        }
    }
}
