/// The whole percents in the menu bar. The title changes only when this value changes.
public struct MenuBarSummary: Equatable, Sendable {
    public let cpu: Int?
    public let memory: Int?
    public let storage: Int?

    public init(cpu: Double?, memory: Double?, storage: Double?) {
        self.cpu = cpu.map(Format.wholePercent)
        self.memory = memory.map(Format.wholePercent)
        self.storage = storage.map(Format.wholePercent)
    }
}

/// The reasons not to sample. Sampling runs only when there is none.
public struct PauseReasons: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let displayAsleep = PauseReasons(rawValue: 1)
    public static let sessionLocked = PauseReasons(rawValue: 2)
    public static let sessionInactive = PauseReasons(rawValue: 4)
}

/// When to sample, in seconds.
public enum SamplingSchedule {
    public static let storageInterval = 300.0

    /// `nil` while sampling is paused.
    public static func interval(popoverOpen: Bool, paused: PauseReasons) -> Double? {
        guard paused.isEmpty else { return nil }
        return popoverOpen ? 2 : 5
    }

    public static func storageIsDue(lastRead: Double?, now: Double) -> Bool {
        guard let lastRead else { return true }
        return now - lastRead >= storageInterval
    }
}
