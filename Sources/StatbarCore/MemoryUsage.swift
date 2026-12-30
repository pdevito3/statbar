public enum MemoryPressure: Equatable, Sendable {
    case normal
    case warning
    case critical

    /// Maps `kern.memorystatus_vm_pressure_level`.
    public init?(kernelLevel: Int32) {
        switch kernelLevel {
        case 1: self = .normal
        case 2: self = .warning
        case 4: self = .critical
        default: return nil
        }
    }
}

/// Page counts from the kernel.
public struct MemoryPages: Equatable, Sendable {
    public let pageSize: UInt64
    public let anonymous: UInt64
    public let purgeable: UInt64
    public let wired: UInt64
    public let compressor: UInt64
    public let fileBacked: UInt64

    public init(
        pageSize: UInt64, anonymous: UInt64, purgeable: UInt64,
        wired: UInt64, compressor: UInt64, fileBacked: UInt64
    ) {
        self.pageSize = pageSize
        self.anonymous = anonymous
        self.purgeable = purgeable
        self.wired = wired
        self.compressor = compressor
        self.fileBacked = fileBacked
    }
}

/// Physical memory in bytes, split the way Activity Monitor splits it.
public struct MemoryUsage: Equatable, Sendable {
    public let total: UInt64
    public let app: UInt64
    public let wired: UInt64
    public let compressed: UInt64
    public let cached: UInt64
    public let swapUsed: UInt64
    /// `nil` when the kernel gives a level that this app does not know.
    public let pressure: MemoryPressure?

    public var used: UInt64 { app + wired + compressed }
    /// What is left of the total. It includes the small part that the kernel keeps for itself and does not report.
    public var free: UInt64 { total.subtractingOrZero(used + cached) }
    public var usedFraction: Double { total == 0 ? 0 : Double(used) / Double(total) }

    public init(total: UInt64, pages: MemoryPages, swapUsed: UInt64, pressure: MemoryPressure?) {
        self.total = total
        app = pages.anonymous.subtractingOrZero(pages.purgeable) * pages.pageSize
        wired = pages.wired * pages.pageSize
        compressed = pages.compressor * pages.pageSize
        cached = (pages.fileBacked + pages.purgeable) * pages.pageSize
        self.swapUsed = swapUsed
        self.pressure = pressure
    }
}

extension UInt64 {
    /// The kernel reads its counters one at a time, so a part can be a little larger than its whole.
    func subtractingOrZero(_ other: UInt64) -> UInt64 {
        self > other ? self - other : 0
    }
}
