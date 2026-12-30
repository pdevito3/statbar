import AppKit
@testable import Statbar
import StatbarCore
import Testing

@MainActor
final class LayoutSettingTests {
    private nonisolated let suite = "statbar-tests-\(UUID().uuidString)"
    private let defaults: UserDefaults

    init() throws {
        defaults = try #require(UserDefaults(suiteName: suite))
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: suite)
    }

    @Test func tabsIsTheDefault() {
        #expect(StatsModel(defaults: defaults).navigation == .tabs(.cpu))
    }

    @Test(arguments: ["grid", "", "List"])
    func anUnknownSavedValueFallsBackToTabs(value: String) {
        defaults.set(value, forKey: "layout")
        #expect(StatsModel(defaults: defaults).navigation.layout == .tabs)
    }

    @Test func aSavedValueOfAnotherTypeFallsBackToTabs() {
        defaults.set(["list"], forKey: "layout")
        #expect(StatsModel(defaults: defaults).navigation.layout == .tabs)
    }

    @Test func aChangeAppliesAtOnceAndTheNextLaunchKeepsIt() {
        let model = StatsModel(defaults: defaults)
        model.setLayout(.list)
        #expect(model.navigation == .overview(lastTopic: .cpu))
        #expect(StatsModel(defaults: defaults).navigation.layout == .list)
        model.setLayout(.tabs)
        #expect(model.navigation == .tabs(.cpu))
        #expect(StatsModel(defaults: defaults).navigation.layout == .tabs)
    }
}

@MainActor
struct PopoverKeyTests {
    private func key(_ characters: String, code: UInt16, _ modifiers: NSEvent.ModifierFlags) throws -> PopoverKey? {
        PopoverKey(try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code
        )))
    }

    @Test func readsTheKeysOfThePopover() throws {
        // A real arrow key event also has the function and numeric pad flags.
        #expect(try key("\u{F702}", code: 123, [.function, .numericPad]) == .left)
        #expect(try key("\u{F703}", code: 124, [.function, .numericPad]) == .right)
        #expect(try key("\u{1B}", code: 53, []) == .escape)
        #expect(try key("2", code: 19, .command) == .number(.memory))
    }

    @Test func leavesOtherKeysAlone() throws {
        #expect(try key("2", code: 19, []) == nil)
        #expect(try key("4", code: 21, .command) == nil)
        #expect(try key("\u{F702}", code: 123, [.control, .option, .function]) == nil)
    }
}
