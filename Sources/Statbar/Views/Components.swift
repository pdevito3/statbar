import StatbarCore
import SwiftUI

/// A highlight under the pointer, for a row that acts as one button.
struct RowButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 6
    // The @State macro needs a compiler plugin that only Xcode has. The plain type does the same work.
    private let isHovered = State(initialValue: false)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .background(
                .primary.opacity(configuration.isPressed ? 0.14 : isHovered.wrappedValue ? 0.07 : 0),
                in: .rect(cornerRadius: cornerRadius)
            )
            .onHover { isHovered.wrappedValue = $0 }
    }
}

struct BackButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 12))
            }
            .padding(.horizontal, 6)
            .frame(height: 22)
        }
        .buttonStyle(RowButtonStyle())
    }
}

/// The first line of a detail: the reading in words, and a note about what is below it.
struct CaptionRow: View {
    let caption: String
    let note: String?

    init(_ caption: String, note: String? = nil) {
        self.caption = caption
        self.note = note
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(caption).font(.system(size: 12).monospacedDigit())
            Spacer(minLength: 0)
            if let note { Text(note).font(.system(size: 10)).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    let title: String
    let note: String?

    init(_ title: String, note: String? = nil) {
        self.title = title
        self.note = note
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if let note { Text(note).font(.system(size: 10)).foregroundStyle(.secondary) }
        }
        .lineLimit(1)
    }
}

struct MessageText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
    }
}

struct ValueRow: View {
    let title: String
    let value: String
    var color: Color?
    var valueColor = Color.primary

    var body: some View {
        HStack(spacing: 6) {
            if let color { Circle().fill(color).frame(width: 7, height: 7) }
            Text(title).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 8)
            Text(value).monospacedDigit().foregroundStyle(valueColor)
        }
        .font(.system(size: 12))
        .accessibilityElement(children: .combine)
    }
}

struct ProcessList: View {
    let note: String
    let processes: Reading<TopProcesses>
    let order: KeyPath<TopProcesses, [ProcessSample]>
    let value: (ProcessSample) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle("Top processes", note: note)
            // The height does not change when the list arrives, so the popover does not jump.
            VStack(spacing: 5) {
                switch processes {
                case .waiting: MessageText("Reading processes...")
                case .unavailable: MessageText("The process list is not available.")
                case .value(let top):
                    ForEach(top[keyPath: order]) { sample in
                        ValueRow(title: sample.name, value: value(sample))
                            .accessibilityIdentifier("process.\(sample.id)")
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 95, maxHeight: 95, alignment: .topLeading)
        }
    }
}

/// One bar with a colored part for each value. The rest of the bar is the track.
struct UsageBar: View {
    struct Part {
        let fraction: Double
        let color: Color
    }

    let parts: [Part]

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(parts.indices, id: \.self) { index in
                    Rectangle()
                        .fill(parts[index].color)
                        .frame(width: geometry.size.width * min(1, max(0, parts[index].fraction)))
                }
            }
        }
        .background(.primary.opacity(0.12))
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}

/// The last five minutes as a filled line, from 0% at the bottom to 100% at the top.
struct HistoryGraph: View {
    let history: History
    let tint: Color

    var body: some View {
        let lines = history.lines(window: StatsModel.historyWindow, maxGap: StatsModel.historyMaxGap)
        ZStack {
            HistoryShape(lines: lines, closed: true).fill(tint.opacity(0.2))
            HistoryShape(lines: lines, closed: false)
                .stroke(tint, style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

private struct HistoryShape: Shape {
    let lines: [[History.Point]]
    let closed: Bool

    func path(in rect: CGRect) -> Path {
        // The inset keeps half of the stroke inside the frame at 0% and at 100%.
        let rect = rect.insetBy(dx: 1, dy: 1)
        var path = Path()
        for line in lines {
            let points = line.map {
                CGPoint(x: rect.minX + $0.time * rect.width, y: rect.maxY - $0.value * rect.height)
            }
            guard let first = points.first, let last = points.last else { continue }
            path.move(to: closed ? CGPoint(x: first.x, y: rect.maxY) : first)
            for point in points { path.addLine(to: point) }
            if closed {
                path.addLine(to: CGPoint(x: last.x, y: rect.maxY))
                path.closeSubpath()
            }
        }
        return path
    }
}
