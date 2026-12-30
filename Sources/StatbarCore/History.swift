/// A fixed-capacity series of fractions, each with the time it was read.
public struct History: Equatable, Sendable {
    public struct Point: Equatable, Sendable {
        public let time: Double
        public let value: Double

        public init(time: Double, value: Double) {
            self.time = time
            self.value = value
        }
    }

    public let capacity: Int
    public private(set) var points: [Point]

    public init(capacity: Int) {
        precondition(capacity > 0)
        self.capacity = capacity
        points = []
        points.reserveCapacity(capacity)
    }

    /// Drops the oldest point when the series is full.
    public mutating func append(_ value: Double, at time: Double) {
        if points.count == capacity { points.removeFirst() }
        points.append(Point(time: time, value: value))
    }

    /// The points of the last `window` seconds as lines, with time scaled to 0...1.
    /// A gap longer than `maxGap` starts a new line, so a pause does not draw as data.
    public func lines(window: Double, maxGap: Double) -> [[Point]] {
        guard let end = points.last?.time else { return [] }
        let start = end - window
        var lines: [[Point]] = []
        var previousTime: Double?
        for point in points where point.time >= start {
            let scaled = Point(time: (point.time - start) / window, value: point.value)
            if let previousTime, point.time - previousTime <= maxGap {
                lines[lines.count - 1].append(scaled)
            } else {
                lines.append([scaled])
            }
            previousTime = point.time
        }
        return lines
    }
}
