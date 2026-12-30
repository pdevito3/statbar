public struct VolumeUsage: Equatable, Identifiable, Sendable {
    public let path: String
    public let name: String
    public let total: UInt64
    public let available: UInt64

    public var id: String { path }
    public var used: UInt64 { total.subtractingOrZero(available) }
    public var usedFraction: Double { total == 0 ? 0 : Double(used) / Double(total) }

    /// `importantAvailable` includes the space that macOS can purge, as Finder shows it.
    /// Volumes that do not support it report zero, so then the plain value applies.
    public init(path: String, name: String, total: UInt64, available: UInt64, importantAvailable: UInt64) {
        self.path = path
        self.name = name
        self.total = total
        self.available = importantAvailable > 0 ? importantAvailable : available
    }
}
