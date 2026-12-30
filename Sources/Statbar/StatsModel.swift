import Foundation
import Observation
import StatbarCore

enum Reading<Value> {
    case waiting
    case value(Value)
    case unavailable

    var value: Value? {
        if case .value(let value) = self { value } else { nil }
    }
}

enum FolderScan {
    case idle
    case scanning(ScanProgress)
    case finished(FolderTrail)
    case cancelled
    case failed

    var isRunning: Bool {
        if case .scanning = self { true } else { false }
    }
}

/// The one owner of live state, of the sampling timer, and of the screen of the popover.
@MainActor
@Observable
final class StatsModel {
    static let historyWindow = 300.0
    static let historyMaxGap = 15.0
    private static let processLimit = 5
    private static let layoutKey = "layout"

    private(set) var navigation: Navigation
    private(set) var cpu = Reading<CPUUsage>.waiting
    private(set) var memory = Reading<MemoryUsage>.waiting
    private(set) var startupVolume = Reading<VolumeUsage>.waiting
    private(set) var volumes = Reading<[VolumeUsage]>.waiting
    private(set) var processes = Reading<TopProcesses>.waiting
    private(set) var cpuHistory = History(capacity: 150)
    private(set) var memoryHistory = History(capacity: 150)
    private(set) var scan = FolderScan.idle {
        didSet { if scan.isRunning != oldValue.isRunning { onScanRunningChange?(scan.isRunning) } }
    }

    @ObservationIgnored private(set) lazy var coreKinds = SystemSampler.coreKinds()
    @ObservationIgnored var onSummaryChange: ((MenuBarSummary) -> Void)?
    @ObservationIgnored var onScanRunningChange: ((Bool) -> Void)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let sampler = SystemSampler()
    @ObservationIgnored private var pauseMonitor: PauseMonitor?
    @ObservationIgnored private var paused: PauseReasons = []
    @ObservationIgnored private var popoverOpen = false
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastCPURead = 0.0
    @ObservationIgnored private var lastStorageRead: Double?
    @ObservationIgnored private var summary = MenuBarSummary(cpu: nil, memory: nil, storage: nil)
    @ObservationIgnored private var storageTask: Task<Void, Never>?
    @ObservationIgnored private var volumesTask: Task<Void, Never>?
    @ObservationIgnored private var processTask: Task<Void, Never>?
    @ObservationIgnored private var scanTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        navigation = Navigation(layout: PopoverLayout(savedValue: defaults.string(forKey: Self.layoutKey)))
    }

    // MARK: Sampling

    func start() {
        pauseMonitor = PauseMonitor { [weak self] in self?.pauseChanged($0) }
        resetCPUBaseline()
        startTimer(firstSampleAfter: 1)
    }

    private func pauseChanged(_ reasons: PauseReasons) {
        let wasPaused = !paused.isEmpty
        paused = reasons
        if wasPaused, reasons.isEmpty {
            // The load over the pause says nothing about now.
            resetCPUBaseline()
            startTimer(firstSampleAfter: 1)
        } else {
            startTimer()
        }
    }

    private func resetCPUBaseline() {
        sampler.resetCPUBaseline()
        lastCPURead = Self.now()
    }

    private func startTimer(firstSampleAfter delay: Double? = nil) {
        timer?.invalidate()
        timer = nil
        guard let interval = SamplingSchedule.interval(popoverOpen: popoverOpen, paused: paused) else { return }
        let timer = Timer(fire: Date(timeIntervalSinceNow: delay ?? interval), interval: interval, repeats: true) {
            [weak self] _ in MainActor.assumeIsolated { self?.sample() }
        }
        timer.tolerance = interval / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func sample() {
        let now = Self.now()
        lastCPURead = now

        if let usage = sampler.cpuUsage() {
            cpu = .value(usage)
            cpuHistory.append(usage.total, at: now)
        } else {
            cpu = .unavailable
        }

        if let usage = sampler.memoryUsage() {
            memory = .value(usage)
            memoryHistory.append(usage.usedFraction, at: now)
        } else {
            memory = .unavailable
        }

        if SamplingSchedule.storageIsDue(lastRead: lastStorageRead, now: now) { readStartupVolume() }
        if popoverOpen { readProcesses() }
        publishSummary()
    }

    private func publishSummary() {
        let new = MenuBarSummary(
            cpu: cpu.value?.total, memory: memory.value?.usedFraction, storage: startupVolume.value?.usedFraction
        )
        guard new != summary else { return }
        summary = new
        onSummaryChange?(new)
    }

    private func readStartupVolume() {
        guard storageTask == nil else { return }
        lastStorageRead = Self.now()
        storageTask = Task {
            let usage = await VolumeReader.startupVolume()
            startupVolume = usage.map(Reading.value) ?? .unavailable
            storageTask = nil
            publishSummary()
        }
    }

    private func readVolumes() {
        guard volumesTask == nil else { return }
        volumesTask = Task {
            let found = await VolumeReader.visibleVolumes()
            volumesTask = nil
            guard popoverOpen else { return }
            volumes = found.isEmpty ? .unavailable : .value(found)
        }
    }

    private func readProcesses() {
        guard processTask == nil, navigation.topicOnScreen?.showsProcesses == true else { return }
        processTask = Task {
            let top = await ProcessLister.top(limit: Self.processLimit)
            processTask = nil
            guard popoverOpen else { return }
            processes = top.map(Reading.value) ?? .unavailable
        }
    }

    /// Seconds on a clock that also runs while the Mac sleeps.
    private static func now() -> Double {
        Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9
    }

    // MARK: Popover

    func popoverWillOpen() {
        pauseMonitor?.userIsPresent()
        popoverOpen = true
        // Two readings that are very close give a load that is mostly noise.
        let canSample = Self.now() - lastCPURead > 1
        if canSample { sample() }
        startTimer(firstSampleAfter: canSample ? nil : 1)
        readStartupVolume()
        readDataOnScreen()
    }

    /// Releases all that only the popover needs.
    func popoverDidClose() {
        popoverOpen = false
        navigation = navigation.home
        cancelScan()
        scan = .idle
        volumes = .waiting
        processes = .waiting
        startTimer()
    }

    func navigate(to navigation: Navigation) {
        guard navigation != self.navigation else { return }
        self.navigation = navigation
        readDataOnScreen()
    }

    /// Changes the layout on screen at once, and saves the choice.
    func setLayout(_ layout: PopoverLayout) {
        defaults.set(layout.rawValue, forKey: Self.layoutKey)
        navigate(to: navigation.changing(to: layout))
    }

    private func readDataOnScreen() {
        guard popoverOpen else { return }
        switch navigation.topicOnScreen {
        case .cpu, .memory: readProcesses()
        case .storage: readVolumes()
        case nil: break
        }
    }

    // MARK: Folder scan

    func startScan() {
        scanTask?.cancel()
        scan = .scanning(ScanProgress(items: 0, bytes: 0))
        let path = NSHomeDirectory()
        scanTask = Task {
            for await event in FolderScanner.scan(path: path) {
                guard !Task.isCancelled else { return }
                switch event {
                case .progress(let progress): scan = .scanning(progress)
                case .finished(let tree): scan = .finished(FolderTrail(root: tree, path: path))
                case .failed: scan = .failed
                }
            }
        }
    }

    func cancelScan() {
        scanTask?.cancel()
        scanTask = nil
        if scan.isRunning { scan = .cancelled }
    }

    func open(_ folder: FolderNode) {
        guard case .finished(let trail) = scan else { return }
        scan = .finished(trail.opening(folder))
    }

    var isInSubfolder: Bool {
        if case .finished(let trail) = scan { trail.parent != nil } else { false }
    }

    func leaveFolder() {
        guard case .finished(let trail) = scan, let parent = trail.parent else { return }
        scan = .finished(parent)
    }
}
