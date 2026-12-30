import StatbarCore
import SwiftUI

struct MemoryDetailView: View {
    let model: StatsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let usage = model.memory.value {
                content(usage)
            } else {
                CaptionRow(model.caption(for: .memory))
            }
            ProcessList(note: "Resident memory", processes: model.processes, order: \.byMemory) {
                Format.memory($0.memory)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 10)
    }

    @ViewBuilder private func content(_ usage: MemoryUsage) -> some View {
        let parts = [
            Part(id: "app", title: "App", bytes: usage.app, color: .memory),
            Part(id: "wired", title: "Wired", bytes: usage.wired, color: .blue),
            Part(id: "compressed", title: "Compressed", bytes: usage.compressed, color: .orange),
            Part(id: "cached", title: "Cached files", bytes: usage.cached, color: .gray),
            Part(id: "free", title: "Free", bytes: usage.free, color: .primary.opacity(0.12)),
        ]

        VStack(alignment: .leading, spacing: 6) {
            CaptionRow(model.caption(for: .memory)).accessibilityIdentifier("memory.used")
            UsageBar(parts: parts.dropLast().map {
                UsageBar.Part(fraction: Double($0.bytes) / Double(max(1, usage.total)), color: $0.color)
            })
            .frame(height: 12)
        }

        VStack(spacing: 5) {
            ForEach(parts) { part in
                ValueRow(title: part.title, value: Format.memory(part.bytes), color: part.color)
                    .accessibilityIdentifier("memory.\(part.id)")
            }
            ValueRow(title: "Pressure", value: usage.pressure.title, valueColor: usage.pressure.color)
                .accessibilityIdentifier("memory.pressure")
            ValueRow(title: "Swap used", value: Format.memory(usage.swapUsed))
                .accessibilityIdentifier("memory.swap")
        }
    }

    private struct Part: Identifiable {
        let id: String
        let title: String
        let bytes: UInt64
        let color: Color
    }
}

private extension MemoryPressure? {
    var title: String {
        switch self {
        case .normal: "Normal"
        case .warning: "High"
        case .critical: "Critical"
        case nil: "Unknown"
        }
    }

    var color: Color {
        switch self {
        case .normal: .green
        case .warning: .orange
        case .critical: .red
        case nil: .secondary
        }
    }
}
