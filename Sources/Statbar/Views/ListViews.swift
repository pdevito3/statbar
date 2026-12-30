import StatbarCore
import SwiftUI

/// The first screen of the List layout.
struct OverviewView: View {
    let model: StatsModel

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Topic.allCases, id: \.self) { topic in
                row(topic)
            }
        }
        .padding(6)
    }

    private func row(_ topic: Topic) -> some View {
        let value = model.percent(of: topic)
        let caption = model.caption(for: topic)
        return Button { model.navigate(to: .detail(topic)) } label: {
            HStack(spacing: 10) {
                Image(systemName: topic.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(topic.tint)
                    .frame(width: 30, height: 30)
                    .background(topic.tint.opacity(0.15), in: .rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(topic.title).font(.system(size: 13, weight: .medium))
                        Text(value).font(.system(size: 13, weight: .semibold).monospacedDigit())
                    }
                    Text(caption)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                graph(topic).frame(width: 72, height: 26)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .frame(height: 50)
        }
        .buttonStyle(RowButtonStyle())
        .accessibilityLabel(topic.title)
        .accessibilityValue("\(value). \(caption)")
        .accessibilityIdentifier("overview.\(topic)")
    }

    @ViewBuilder private func graph(_ topic: Topic) -> some View {
        switch topic {
        case .cpu: HistoryGraph(history: model.cpuHistory, tint: topic.tint)
        case .memory: HistoryGraph(history: model.memoryHistory, tint: topic.tint)
        case .storage:
            UsageBar(parts: [
                UsageBar.Part(fraction: model.startupVolume.value?.usedFraction ?? 0, color: topic.tint)
            ])
            .frame(height: 6)
        }
    }
}

/// Goes above a detail in the List layout.
struct DetailHeader: View {
    let model: StatsModel
    let topic: Topic

    var body: some View {
        HStack(spacing: 8) {
            BackButton(title: "Back") { model.navigate(to: model.navigation.home) }
                .accessibilityIdentifier("detail.back")
            Text(topic.title)
                .font(.system(size: 13, weight: .semibold))
                .accessibilityIdentifier("detail.title")
            Spacer(minLength: 0)
            Text(model.percent(of: topic))
                .font(.system(size: 17, weight: .semibold).monospacedDigit())
                .foregroundStyle(topic.tint)
                .accessibilityIdentifier("detail.value")
        }
        .padding(.leading, Metrics.margin - 6)
        .padding(.trailing, Metrics.margin)
        .frame(height: 40)
    }
}
