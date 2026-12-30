import AppKit
import StatbarCore
import SwiftUI

struct FooterView: View {
    let model: StatsModel
    let loginItem: LoginItem

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let message = loginItem.message {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .accessibilityIdentifier("footer.message")
            }
            HStack(spacing: 0) {
                FooterButton(title: "Activity Monitor", action: openActivityMonitor)
                    .accessibilityIdentifier("footer.activityMonitor")
                Spacer(minLength: 0)
                settings
                FooterButton(title: "Quit") { NSApp.terminate(nil) }
                    .accessibilityIdentifier("footer.quit")
            }
        }
        .padding(.horizontal, Metrics.margin - 6)
        .padding(.vertical, 6)
    }

    private var settings: some View {
        Menu {
            Picker("Layout", selection: Binding(get: { model.navigation.layout }, set: model.setLayout)) {
                ForEach(PopoverLayout.allCases, id: \.self) { Text($0.title) }
            }
            .pickerStyle(.inline)
            Toggle("Launch at Login", isOn: Binding(get: { loginItem.isEnabled }, set: loginItem.setEnabled))
        } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 13))
                .frame(width: 28, height: 22)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(RowButtonStyle())
        .fixedSize()
        .accessibilityLabel("Settings")
        .accessibilityIdentifier("footer.settings")
    }

    private func openActivityMonitor() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor") else {
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}

private struct FooterButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 12)).padding(.horizontal, 6).frame(height: 22)
        }
        .buttonStyle(RowButtonStyle())
    }
}

private extension PopoverLayout {
    var title: String {
        switch self {
        case .tabs: "Tabs"
        case .list: "List"
        }
    }
}
