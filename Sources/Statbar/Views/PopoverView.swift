import StatbarCore
import SwiftUI

struct PopoverView: View {
    let model: StatsModel
    let loginItem: LoginItem

    var body: some View {
        VStack(spacing: 0) {
            switch model.navigation {
            case .tabs(let topic):
                TabStrip(model: model, selection: topic)
                Divider()
                detail(topic)
            case .overview:
                OverviewView(model: model)
            case .detail(let topic):
                DetailHeader(model: model, topic: topic)
                Divider()
                detail(topic)
            }
            Divider()
            FooterView(model: model, loginItem: loginItem)
        }
        .frame(width: Metrics.width)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Every topic has the same height, so the popover does not move or resize when the topic changes.
    private func detail(_ topic: Topic) -> some View {
        Group {
            switch topic {
            case .cpu: CPUDetailView(model: model)
            case .memory: MemoryDetailView(model: model)
            case .storage: StorageDetailView(model: model)
            }
        }
        .frame(height: Metrics.detailHeight, alignment: .top)
    }
}

enum Metrics {
    static let width: CGFloat = 320
    static let margin: CGFloat = 14
    static let detailHeight: CGFloat = 330
}

extension Color {
    static let cpu = Color.blue
    static let memory = Color.green
    static let storage = Color.orange
}

extension Topic {
    var title: String {
        switch self {
        case .cpu: "CPU"
        case .memory: "Memory"
        case .storage: "Storage"
        }
    }

    var symbol: String {
        switch self {
        case .cpu: "cpu"
        case .memory: "memorychip"
        case .storage: "internaldrive"
        }
    }

    var tint: Color {
        switch self {
        case .cpu: .cpu
        case .memory: .memory
        case .storage: .storage
        }
    }
}

extension StatsModel {
    func percent(of topic: Topic) -> String {
        let fraction = switch topic {
        case .cpu: cpu.value?.total
        case .memory: memory.value?.usedFraction
        case .storage: startupVolume.value?.usedFraction
        }
        return fraction.map(Format.percent) ?? "--%"
    }

    func caption(for topic: Topic) -> String {
        switch topic {
        case .cpu:
            cpu.caption { "User \(Format.percent($0.user)), system \(Format.percent($0.system))" }
        case .memory:
            memory.caption { "\(Format.memory($0.used)) of \(Format.memory($0.total)) used" }
        case .storage:
            startupVolume.caption { "\(Format.storage($0.available)) available" }
        }
    }
}

private extension Reading {
    func caption(_ text: (Value) -> String) -> String {
        switch self {
        case .waiting: "Reading..."
        case .value(let value): text(value)
        case .unavailable: "Not available"
        }
    }
}
