/// The kernel's tick counters for one core. Each counter wraps at `UInt32.max`.
public struct CPUTicks: Equatable, Sendable {
    public let user: UInt32
    public let system: UInt32
    public let idle: UInt32
    public let nice: UInt32

    public init(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

/// CPU load between two readings. Each value is a fraction from 0 to 1.
public struct CPUUsage: Equatable, Sendable {
    public let user: Double
    public let system: Double
    public let perCore: [Double]

    public var total: Double { user + system }
    public var idle: Double { max(0, 1 - total) }

    /// Returns `nil` when the readings cannot be compared: no tick elapsed, or the core count changed.
    public init?(from earlier: [CPUTicks], to later: [CPUTicks]) {
        guard earlier.count == later.count else { return nil }

        var userTicks: UInt64 = 0
        var systemTicks: UInt64 = 0
        var allTicks: UInt64 = 0
        var cores: [Double] = []
        cores.reserveCapacity(later.count)

        for (old, new) in zip(earlier, later) {
            let coreUser = UInt64(new.user &- old.user) + UInt64(new.nice &- old.nice)
            let coreSystem = UInt64(new.system &- old.system)
            let coreAll = coreUser + coreSystem + UInt64(new.idle &- old.idle)
            userTicks += coreUser
            systemTicks += coreSystem
            allTicks += coreAll
            cores.append(coreAll == 0 ? 0 : Double(coreUser + coreSystem) / Double(coreAll))
        }

        guard allTicks > 0 else { return nil }
        user = Double(userTicks) / Double(allTicks)
        system = Double(systemTicks) / Double(allTicks)
        perCore = cores
    }
}

/// The kind of core at each processor index.
public enum CoreKind: Sendable {
    case efficiency
    case performance
}

/// Cores of one kind, with the processor index of each.
public struct CoreGroup: Equatable, Sendable {
    /// `nil` when the machine does not report its core kinds.
    public let kind: CoreKind?
    public let indexes: [Int]

    public init(kind: CoreKind?, indexes: [Int]) {
        self.kind = kind
        self.indexes = indexes
    }

    /// Groups cores by kind. Gives one group without a kind unless `kinds` covers every core.
    public static func groups(coreCount: Int, kinds: [Int: CoreKind]) -> [CoreGroup] {
        let all = Array(0..<coreCount)
        guard coreCount > 0, all.allSatisfy({ kinds[$0] != nil }) else {
            return [CoreGroup(kind: nil, indexes: all)]
        }
        return [CoreKind.efficiency, .performance].compactMap { kind in
            let indexes = all.filter { kinds[$0] == kind }
            return indexes.isEmpty ? nil : CoreGroup(kind: kind, indexes: indexes)
        }
    }
}
