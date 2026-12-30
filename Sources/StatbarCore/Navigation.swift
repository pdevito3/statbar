public enum Topic: CaseIterable, Sendable {
    case cpu
    case memory
    case storage

    public var showsProcesses: Bool { self != .storage }

    fileprivate func neighbor(_ step: Int) -> Topic? {
        guard let index = Self.allCases.firstIndex(of: self) else { return nil }
        let next = index + step
        return Self.allCases.indices.contains(next) ? Self.allCases[next] : nil
    }
}

/// The saved setting. The raw value is what UserDefaults holds.
public enum PopoverLayout: String, CaseIterable, Sendable {
    case tabs
    case list

    public init(savedValue: String?) {
        self = savedValue.flatMap(Self.init(rawValue:)) ?? .tabs
    }
}

/// The screen of the popover. Each layout has only its own screens. The topic is never lost,
/// so a change of layout or a new open can start from the topic that the user saw last.
public enum Navigation: Equatable, Sendable {
    case tabs(Topic)
    case overview(lastTopic: Topic)
    case detail(Topic)

    /// The first screen after a launch.
    public init(layout: PopoverLayout) {
        self = Self.home(of: layout, topic: .cpu)
    }

    public var layout: PopoverLayout {
        switch self {
        case .tabs: .tabs
        case .overview, .detail: .list
        }
    }

    /// `nil` on the overview.
    public var topicOnScreen: Topic? {
        switch self {
        case .tabs(let topic), .detail(let topic): topic
        case .overview: nil
        }
    }

    public func changing(to layout: PopoverLayout) -> Navigation {
        layout == self.layout ? self : Self.home(of: layout, topic: lastTopic)
    }

    /// Where a layout starts: Tabs on the last tab, List on the overview.
    public var home: Navigation { Self.home(of: layout, topic: lastTopic) }

    private static func home(of layout: PopoverLayout, topic: Topic) -> Navigation {
        switch layout {
        case .tabs: .tabs(topic)
        case .list: .overview(lastTopic: topic)
        }
    }

    private var lastTopic: Topic {
        switch self {
        case .tabs(let topic), .detail(let topic), .overview(let topic): topic
        }
    }
}

public enum PopoverKey: Equatable, Sendable {
    case escape
    case left
    case right
    case number(Topic)
}

public enum PopoverCommand: Equatable, Sendable {
    case closePopover
    case leaveFolder
    case navigate(Navigation)
}

extension Navigation {
    /// `nil` when the key does nothing on this screen. `inSubfolder` is true below the top of the scanned tree.
    public func command(for key: PopoverKey, inSubfolder: Bool) -> PopoverCommand? {
        switch (key, self) {
        case (.escape, _) where topicOnScreen == .storage && inSubfolder: .leaveFolder
        case (.escape, .detail): .navigate(home)
        case (.escape, _): .closePopover
        case (.left, .tabs(let topic)): topic.neighbor(-1).map { .navigate(.tabs($0)) }
        case (.right, .tabs(let topic)): topic.neighbor(1).map { .navigate(.tabs($0)) }
        case (.number(let topic), .tabs): .navigate(.tabs(topic))
        case (.left, _), (.right, _), (.number, _): nil
        }
    }
}
