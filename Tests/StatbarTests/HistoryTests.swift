import StatbarCore
import Testing

struct HistoryTests {
    @Test func dropsTheOldestPointWhenFull() {
        var history = History(capacity: 3)
        for step in 1...5 { history.append(Double(step) / 10, at: Double(step)) }
        #expect(history.points.map(\.value) == [0.3, 0.4, 0.5])
        #expect(history.capacity == 3)
    }

    @Test func placesPointsByTimeAndLeavesOutOldOnes() {
        var history = History(capacity: 10)
        for (time, value) in [(0.0, 0.9), (100, 0.1), (110, 0.2), (200, 0.3)] { history.append(value, at: time) }
        let lines = history.lines(window: 100, maxGap: 100)
        #expect(lines == [[
            History.Point(time: 0, value: 0.1), History.Point(time: 0.1, value: 0.2), History.Point(time: 1, value: 0.3),
        ]])
    }

    @Test func aPauseBreaksTheLine() {
        var history = History(capacity: 10)
        for time in [0.0, 5, 50, 55] { history.append(0.5, at: time) }
        #expect(history.lines(window: 100, maxGap: 15).map(\.count) == [2, 2])
    }

    @Test func anEmptyHistoryHasNoLines() {
        #expect(History(capacity: 3).lines(window: 100, maxGap: 15).isEmpty)
    }
}
