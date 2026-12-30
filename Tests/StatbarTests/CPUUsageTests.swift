import StatbarCore
import Testing

struct CPUUsageTests {
    private func ticks(_ user: UInt32, _ system: UInt32, _ idle: UInt32, _ nice: UInt32 = 0) -> CPUTicks {
        CPUTicks(user: user, system: system, idle: idle, nice: nice)
    }

    @Test func splitsLoadIntoUserAndSystem() throws {
        let usage = try #require(CPUUsage(
            from: [ticks(100, 100, 100), ticks(0, 0, 0)],
            to: [ticks(130, 110, 160), ticks(0, 0, 90, 10)]
        ))
        #expect(usage.user == 0.2)
        #expect(usage.system == 0.05)
        #expect(usage.total == 0.25)
        #expect(usage.idle == 0.75)
        #expect(usage.perCore == [0.4, 0.1])
    }

    @Test func countersThatWrapGiveTheTrueLoad() throws {
        let usage = try #require(CPUUsage(
            from: [ticks(.max - 9, .max, .max - 49)],
            to: [ticks(20, 9, 10)]
        ))
        // User +30, system +10, idle +60.
        #expect(usage.user == 0.3)
        #expect(usage.system == 0.1)
    }

    @Test func noElapsedTicksGivesNoUsage() {
        #expect(CPUUsage(from: [ticks(5, 5, 5)], to: [ticks(5, 5, 5)]) == nil)
        #expect(CPUUsage(from: [], to: []) == nil)
    }

    @Test func aCoreWithNoElapsedTicksIsIdle() throws {
        let usage = try #require(CPUUsage(
            from: [ticks(5, 5, 5), ticks(0, 0, 0)],
            to: [ticks(5, 5, 5), ticks(50, 0, 50)]
        ))
        #expect(usage.perCore == [0, 0.5])
        #expect(usage.total == 0.5)
    }

    @Test func aChangedCoreCountGivesNoUsage() {
        #expect(CPUUsage(from: [ticks(1, 1, 1)], to: [ticks(2, 2, 2), ticks(2, 2, 2)]) == nil)
    }

    @Test func groupsCoresByKind() {
        let groups = CoreGroup.groups(coreCount: 3, kinds: [0: .performance, 1: .efficiency, 2: .performance])
        #expect(groups == [
            CoreGroup(kind: .efficiency, indexes: [1]),
            CoreGroup(kind: .performance, indexes: [0, 2]),
        ])
    }

    @Test func coresStayUnlabelledWhenAKindIsUnknown() {
        #expect(CoreGroup.groups(coreCount: 2, kinds: [0: .performance]) == [CoreGroup(kind: nil, indexes: [0, 1])])
    }
}
