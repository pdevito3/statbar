import AppKit
import StatbarCore

/// Watches the display and the session, and tells when sampling must pause.
@MainActor
final class PauseMonitor: NSObject {
    private let onChange: (PauseReasons) -> Void
    private var reasons: PauseReasons = [] {
        didSet { if reasons != oldValue { onChange(reasons) } }
    }

    init(
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
        distributed: NotificationCenter = DistributedNotificationCenter.default(),
        onChange: @escaping (PauseReasons) -> Void
    ) {
        self.onChange = onChange
        super.init()
        workspace.addObserver(self, selector: #selector(displaySlept), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(displayWoke), name: NSWorkspace.screensDidWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionResigned), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.addObserver(self, selector: #selector(sessionActivated), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        distributed.addObserver(self, selector: #selector(sessionLocked), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        distributed.addObserver(self, selector: #selector(sessionUnlocked), name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
    }

    /// A click on the menu bar item proves that the display is on and the session is unlocked.
    /// This recovers from a wake or unlock notification that did not arrive.
    func userIsPresent() {
        reasons = []
    }

    @objc private func displaySlept() { reasons.insert(.displayAsleep) }
    @objc private func displayWoke() { reasons.remove(.displayAsleep) }
    @objc private func sessionLocked() { reasons.insert(.sessionLocked) }
    @objc private func sessionUnlocked() { reasons.remove(.sessionLocked) }
    @objc private func sessionResigned() { reasons.insert(.sessionInactive) }
    @objc private func sessionActivated() { reasons.remove(.sessionInactive) }
}
