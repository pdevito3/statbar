import AppKit
import StatbarCore
import SwiftUI

/// Owns the menu bar item, and builds the popover only while it is open.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: StatsModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let itemView = MenuBarView()
    private var popover: NSPopover?
    private var keyMonitor: Any?

    init(model: StatsModel) {
        self.model = model
        super.init()
        item.length = itemView.width
        if let button = item.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.setAccessibilityIdentifier("menubar.item")
            itemView.frame = button.bounds
            itemView.autoresizingMask = [.width, .height]
            button.addSubview(itemView)
            // The window server then converts colors to the display. Conversion in this process cost 1 to 2 MB.
            button.window?.colorSpace = .sRGB
        }
        show(MenuBarSummary(cpu: nil, memory: nil, storage: nil))
        model.onSummaryChange = { [weak self] in self?.show($0) }
        model.onScanRunningChange = { [weak self] in self?.popover?.behavior = Self.behavior(scanRunning: $0) }
    }

    private func show(_ summary: MenuBarSummary) {
        itemView.show(summary)
        item.button?.setAccessibilityLabel(MenuBarView.spokenText(for: summary))
    }

    @objc private func togglePopover() {
        if let popover {
            popover.performClose(nil)
        } else {
            openPopover()
        }
    }

    private func openPopover() {
        guard let button = item.button else { return }
        model.popoverWillOpen()
        let loginItem = LoginItem()
        loginItem.refresh()
        let content = NSHostingController(rootView: PopoverView(model: model, loginItem: loginItem))
        content.sizingOptions = .preferredContentSize
        let popover = NSPopover()
        popover.behavior = Self.behavior(scanRunning: false)
        popover.contentViewController = content
        popover.delegate = self
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        content.view.window?.colorSpace = .sRGB
        content.view.window?.makeKey()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let key = PopoverKey(event), press(key) else { return event }
            return nil
        }
    }

    /// Returns false when the key does nothing here.
    private func press(_ key: PopoverKey) -> Bool {
        switch model.navigation.command(for: key, inSubfolder: model.isInSubfolder) {
        case .closePopover: popover?.performClose(nil)
        case .leaveFolder: model.leaveFolder()
        case .navigate(let navigation): model.navigate(to: navigation)
        case nil: return false
        }
        return true
    }

    /// macOS can ask for access to a folder during a scan. A click on that prompt must not close the popover.
    private static func behavior(scanRunning: Bool) -> NSPopover.Behavior {
        scanRunning ? .applicationDefined : .transient
    }

    func popoverDidClose(_ notification: Notification) {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        popover?.contentViewController = nil
        popover = nil
        model.popoverDidClose()
    }
}

extension PopoverKey {
    init?(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        switch (event.charactersIgnoringModifiers, event.specialKey, modifiers) {
        case ("\u{1B}", _, []): self = .escape
        case (_, .leftArrow, []): self = .left
        case (_, .rightArrow, []): self = .right
        case ("1", _, .command): self = .number(.cpu)
        case ("2", _, .command): self = .number(.memory)
        case ("3", _, .command): self = .number(.storage)
        default: return nil
        }
    }
}
