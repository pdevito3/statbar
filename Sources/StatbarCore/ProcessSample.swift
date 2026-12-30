public struct ProcessSample: Equatable, Identifiable, Sendable {
    public let id: Int32
    public let name: String
    /// Percent of one core, so a process with many threads can go above 100.
    public let cpuPercent: Double
    /// Resident memory in bytes.
    public let memory: UInt64

    public init(id: Int32, name: String, cpuPercent: Double, memory: UInt64) {
        self.id = id
        self.name = name
        self.cpuPercent = cpuPercent
        self.memory = memory
    }

    /// Parses `ps -o pid=,pcpu=,rss=,comm=`. Skips each line that does not have this shape.
    public static func parse(psOutput: String) -> [ProcessSample] {
        psOutput.split(separator: "\n").compactMap(ProcessSample.init(psLine:))
    }

    init?(psLine: Substring) {
        let fields = psLine.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
        guard fields.count == 4,
              let pid = Int32(fields[0]), pid >= 0,
              let cpu = Double(fields[1]), cpu.isFinite, cpu >= 0,
              let kilobytes = UInt64(fields[2]), kilobytes <= UInt64.max / 1024
        else { return nil }

        var name = fields[3]
        while name.last == " " { name.removeLast() }
        guard !name.isEmpty else { return nil }
        self.init(id: pid, name: String(name), cpuPercent: cpu, memory: kilobytes * 1024)
    }
}

/// The largest processes in each order, from one run of `ps`.
public struct TopProcesses: Equatable, Sendable {
    public let byCPU: [ProcessSample]
    public let byMemory: [ProcessSample]

    /// Equal processes keep a fixed order, so rows do not swap places.
    public init(_ samples: [ProcessSample], limit: Int) {
        byCPU = Array(samples.sorted { ($1.cpuPercent, $0.id) < ($0.cpuPercent, $1.id) }.prefix(limit))
        byMemory = Array(samples.sorted { ($1.memory, $0.id) < ($0.memory, $1.id) }.prefix(limit))
    }
}
