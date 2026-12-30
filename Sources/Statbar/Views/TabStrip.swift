import StatbarCore
import SwiftUI

/// The three values, which are also the tabs.
struct TabStrip: View {
    let model: StatsModel
    let selection: Topic

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Topic.allCases, id: \.self) { topic in
                tab(topic)
            }
        }
        .padding(8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Topics")
    }

    private func tab(_ topic: Topic) -> some View {
        let isSelected = topic == selection
        let value = model.percent(of: topic)
        return Button { model.navigate(to: .tabs(topic)) } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(topic.title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                Text(value)
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .foregroundStyle(topic.tint)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(topic.tint.opacity(isSelected ? 0.14 : 0), in: .rect(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8).strokeBorder(topic.tint.opacity(isSelected ? 0.55 : 0))
            }
        }
        .buttonStyle(RowButtonStyle(cornerRadius: 8))
        .accessibilityLabel(topic.title)
        .accessibilityValue(value)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab.\(topic)")
    }
}
