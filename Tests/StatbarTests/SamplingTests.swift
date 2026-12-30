import AppKit
@testable import Statbar
import StatbarCore
import Testing

struct SamplingTests {
    @Test func samplesFasterWhileThePopoverIsOpen() {
        #expect(SamplingSchedule.interval(popoverOpen: false, paused: []) == 5)
        #expect(SamplingSchedule.interval(popoverOpen: true, paused: []) == 2)
    }

    @Test(arguments: [PauseReasons.displayAsleep, .sessionLocked, .sessionInactive, [.displayAsleep, .sessionLocked]])
    func doesNotSampleWhilePaused(reasons: PauseReasons) {
        #expect(SamplingSchedule.interval(popoverOpen: false, paused: reasons) == nil)
        #expect(SamplingSchedule.interval(popoverOpen: true, paused: reasons) == nil)
    }

    @Test func readsStorageEveryFiveMinutes() {
        #expect(SamplingSchedule.storageIsDue(lastRead: nil, now: 0))
        #expect(!SamplingSchedule.storageIsDue(lastRead: 100, now: 399))
        #expect(SamplingSchedule.storageIsDue(lastRead: 100, now: 400))
    }

    @Test func theSummaryChangesOnlyWithItsText() {
        let summary = MenuBarSummary(cpu: 0.121, memory: 0.5, storage: nil)
        #expect(summary == MenuBarSummary(cpu: 0.124, memory: 0.5, storage: nil))
        #expect(summary != MenuBarSummary(cpu: 0.126, memory: 0.5, storage: nil))
    }
}

@MainActor
struct PauseMonitorTests {
    /// Private centers, so the test does not tell other apps that the display slept.
    private let workspace = NotificationCenter()
    private let distributed = NotificationCenter()

    @Test func staysPausedUntilEachReasonEnds() {
        var seen: [PauseReasons] = []
        let monitor = PauseMonitor(workspace: workspace, distributed: distributed) { seen.append($0) }
        distributed.post(name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        workspace.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        distributed.post(name: Notification.Name("com.apple.screenIsUnlocked"), object: nil)
        #expect(seen == [.sessionLocked, [.sessionLocked, .displayAsleep], .sessionLocked, []])
        withExtendedLifetime(monitor) {}
    }

    @Test func pausesForAnotherUserSession() {
        var seen: [PauseReasons] = []
        let monitor = PauseMonitor(workspace: workspace, distributed: distributed) { seen.append($0) }
        workspace.post(name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        workspace.post(name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        #expect(seen == [.sessionInactive, []])
        withExtendedLifetime(monitor) {}
    }

    @Test func aClickEndsAPauseWhoseEndWasMissed() {
        var seen: [PauseReasons] = []
        let monitor = PauseMonitor(workspace: workspace, distributed: distributed) { seen.append($0) }
        workspace.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        monitor.userIsPresent()
        monitor.userIsPresent()
        #expect(seen == [.displayAsleep, []])
    }
}
