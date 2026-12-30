import StatbarCore
import Testing

struct NavigationTests {
    @Test func tabsStartsOnCPUAndListStartsOnTheOverview() {
        #expect(Navigation(layout: .tabs) == .tabs(.cpu))
        #expect(Navigation(layout: .list).topicOnScreen == nil)
    }

    @Test func aChangeOfLayoutStartsTheNewLayoutAndKeepsTheTopic() {
        let list = Navigation.tabs(.memory).changing(to: .list)
        #expect(list == .overview(lastTopic: .memory))
        #expect(list.changing(to: .tabs) == .tabs(.memory))
        #expect(Navigation.detail(.storage).changing(to: .tabs) == .tabs(.storage))
    }

    @Test func theSameLayoutKeepsTheScreen() {
        #expect(Navigation.detail(.storage).changing(to: .list) == .detail(.storage))
    }

    @Test func theNextOpenShowsTheLastTabOrTheOverview() {
        #expect(Navigation.tabs(.storage).home == .tabs(.storage))
        #expect(Navigation.detail(.storage).home == .overview(lastTopic: .storage))
    }

    @Test(arguments: [
        (Navigation.tabs(.storage), true, PopoverCommand.leaveFolder),
        (.detail(.storage), true, .leaveFolder),
        (.detail(.storage), false, .navigate(.overview(lastTopic: .storage))),
        (.tabs(.storage), false, .closePopover),
        (.overview(lastTopic: .storage), false, .closePopover),
        // The folder stays open behind another topic, and Escape must not change what is not on screen.
        (.tabs(.cpu), true, .closePopover),
        (.detail(.cpu), true, .navigate(.overview(lastTopic: .cpu))),
        (.overview(lastTopic: .storage), true, .closePopover),
    ])
    func escapeGoesUpThenBackThenCloses(screen: Navigation, inSubfolder: Bool, command: PopoverCommand) {
        #expect(screen.command(for: .escape, inSubfolder: inSubfolder) == command)
    }

    @Test(arguments: [
        (Topic.cpu, PopoverKey.right, Topic.memory), (.memory, .right, .storage),
        (.storage, .left, .memory), (.memory, .left, .cpu),
        (.cpu, .number(.storage), .storage), (.storage, .number(.cpu), .cpu),
    ])
    func keysChangeTheTab(from: Topic, key: PopoverKey, to: Topic) {
        #expect(Navigation.tabs(from).command(for: key, inSubfolder: false) == .navigate(.tabs(to)))
    }

    @Test func theArrowsStopAtTheFirstAndLastTab() {
        #expect(Navigation.tabs(.cpu).command(for: .left, inSubfolder: false) == nil)
        #expect(Navigation.tabs(.storage).command(for: .right, inSubfolder: false) == nil)
    }

    @Test(arguments: [Navigation.overview(lastTopic: .memory), .detail(.memory)], [PopoverKey.left, .right, .number(.cpu)])
    func theTabKeysDoNothingInList(screen: Navigation, key: PopoverKey) {
        #expect(screen.command(for: key, inSubfolder: false) == nil)
    }
}
