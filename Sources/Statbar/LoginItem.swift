import Observation
import ServiceManagement

/// The Launch at Login setting. macOS owns the state, so this only reads and asks.
@MainActor
@Observable
final class LoginItem {
    private(set) var isEnabled = false
    private(set) var message: String?

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        message = status == .requiresApproval ? "Allow Statbar in System Settings, Login Items." : nil
    }

    func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
        } catch {
            refresh()
            message = message ?? "Launch at Login could not be changed."
        }
    }
}
