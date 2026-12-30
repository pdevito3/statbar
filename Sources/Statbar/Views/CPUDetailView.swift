import StatbarCore
import SwiftUI

struct CPUDetailView: View {
    let model: StatsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                CaptionRow(model.caption(for: .cpu), note: "Last 5 minutes")
                    .accessibilityIdentifier("cpu.caption")
                HistoryGraph(history: model.cpuHistory, tint: .cpu)
                    .frame(minHeight: 40, maxHeight: .infinity)
                    .background(.primary.opacity(0.05), in: .rect(cornerRadius: 4))
                    .accessibilityElement()
                    .accessibilityLabel("CPU history, last 5 minutes")
                    .accessibilityIdentifier("cpu.history")
            }
            cores
            ProcessList(note: "100% is one core", processes: model.processes, order: \.byCPU) {
                Format.processPercent($0.cpuPercent)
            }
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 10)
    }

    private var cores: some View {
        // The device tree gives the core count before the first reading, so the bars do not appear late.
        let loads = model.cpu.value?.perCore ?? Array(repeating: 0, count: model.coreKinds.count)
        return HStack(alignment: .top, spacing: 14) {
            ForEach(CoreGroup.groups(coreCount: loads.count, kinds: model.coreKinds), id: \.indexes) { group in
                VStack(alignment: .leading, spacing: 6) {
                    SectionTitle(group.kind.title)
                    HStack(spacing: 4) {
                        ForEach(group.indexes, id: \.self) { index in
                            CoreBar(index: index, load: loads[index])
                        }
                    }
                }
                .fixedSize(horizontal: group.kind == .efficiency, vertical: false)
            }
        }
    }
}

private extension CoreKind? {
    var title: String {
        switch self {
        case .efficiency: "Efficiency cores"
        case .performance: "Performance cores"
        case nil: "Cores"
        }
    }
}

private struct CoreBar: View {
    let index: Int
    let load: Double

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                Rectangle().fill(Color.cpu).frame(height: geometry.size.height * load)
            }
        }
        .frame(minWidth: 16, maxWidth: .infinity)
        .frame(height: 34)
        .background(.primary.opacity(0.08))
        .clipShape(.rect(cornerRadius: 3))
        .accessibilityElement()
        .accessibilityLabel("Core \(index)")
        .accessibilityValue(Format.percent(load))
        .accessibilityIdentifier("cpu.core.\(index)")
    }
}
