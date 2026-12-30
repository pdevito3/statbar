import AppKit
import StatbarCore

/// Draws the menu bar item: a small label over an exact percent, for each value. A new title makes AppKit lay out
/// and draw the whole button again, and that cost more CPU time than all sampling. This view draws every glyph
/// once into one image. An update then only selects which part of that image each layer shows.
@MainActor
final class MenuBarView: NSView {
    private static let labels = ["CPU", "MEM", "SSD"]
    private static let digits = Array("0123456789%-")
    private static let margin: CGFloat = 5
    private static let gap: CGFloat = 8

    private struct Column {
        let label = CALayer()
        let glyphs = (0..<4).map { _ in CALayer() }
        var text = ""
    }

    private var columns = labels.map { _ in Column() }
    private var atlas: GlyphAtlas
    /// Holds "100%", so the item keeps its width.
    private let columnWidth: CGFloat
    let width: CGFloat

    init() {
        atlas = GlyphAtlas(labels: Self.labels, digits: Self.digits, scale: 2)
        columnWidth = max(atlas.width(of: "100%"), atlas.labels.map(\.width).max() ?? 0).rounded(.up)
        let count = CGFloat(Self.labels.count)
        width = Self.margin * 2 + columnWidth * count + Self.gap * (count - 1)
        super.init(frame: .zero)
        layer = CALayer()
        wantsLayer = true
        for column in columns { ([column.label] + column.glyphs).forEach { layer?.addSublayer($0) } }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    /// Clicks go to the button below.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        redrawAtlas()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        redrawAtlas()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        withoutAnimation { columns.indices.forEach(place) }
    }

    func show(_ summary: MenuBarSummary) {
        withoutAnimation {
            for (index, value) in [summary.cpu, summary.memory, summary.storage].enumerated() {
                let text = value.map { "\($0)%" } ?? "--"
                guard columns[index].text != text else { continue }
                columns[index].text = text
                place(index)
            }
        }
    }

    static func spokenText(for summary: MenuBarSummary) -> String {
        func spoken(_ value: Int?) -> String { value.map { "\($0)%" } ?? "no reading" }
        return "CPU \(spoken(summary.cpu)), memory \(spoken(summary.memory)), storage \(spoken(summary.storage))"
    }

    private func redrawAtlas() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            atlas = GlyphAtlas(labels: Self.labels, digits: Self.digits, scale: window?.backingScaleFactor ?? 2)
        }
        withoutAnimation {
            for layer in columns.flatMap({ [$0.label] + $0.glyphs }) { layer.contents = atlas.image }
            columns.indices.forEach(place)
        }
    }

    /// Centers the label and the percent in the column.
    private func place(_ index: Int) {
        let column = columns[index]
        let left = Self.margin + CGFloat(index) * (columnWidth + Self.gap)
        func start(_ width: CGFloat) -> CGFloat {
            left + ((columnWidth - width) / 2 * atlas.scale).rounded() / atlas.scale
        }

        let label = atlas.labels[index]
        set(column.label, to: label, x: start(label.width))

        var x = start(atlas.width(of: column.text))
        let characters = Array(column.text)
        for (position, layer) in column.glyphs.enumerated() {
            layer.isHidden = position >= characters.count
            guard position < characters.count, let cell = atlas.digits[characters[position]] else { continue }
            set(layer, to: cell, x: x)
            x += cell.width
        }
    }

    private func set(_ layer: CALayer, to cell: GlyphAtlas.Cell, x: CGFloat) {
        let y = ((bounds.height - GlyphAtlas.height) / 2 * atlas.scale).rounded() / atlas.scale
        layer.frame = CGRect(x: x, y: y, width: cell.width, height: GlyphAtlas.height)
        layer.contentsRect = cell.contentsRect
    }

    private func withoutAnimation(_ change: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        change()
        CATransaction.commit()
    }
}

/// One image that holds the labels and then the digits, side by side. Each is already at its height in the item.
@MainActor
private struct GlyphAtlas {
    struct Cell {
        let width: CGFloat
        let contentsRect: CGRect
    }

    static let height: CGFloat = 18
    private static let labelBaseline: CGFloat = 11.5
    private static let digitBaseline: CGFloat = 1.5

    let scale: CGFloat
    let labels: [Cell]
    let digits: [Character: Cell]
    let image: CGImage?

    init(labels: [String], digits: [Character], scale: CGFloat) {
        let labelFont = NSFont.systemFont(ofSize: 7, weight: .semibold)
        let digitFont = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        // The label is dimmer than its value.
        let texts = labels.map {
            NSAttributedString(string: $0, attributes: [
                .font: labelFont, .foregroundColor: NSColor.black.withAlphaComponent(0.7), .kern: 0.2,
            ])
        } + digits.map {
            NSAttributedString(string: String($0), attributes: [.font: digitFont, .foregroundColor: NSColor.black])
        }
        // Each cell starts and ends on a pixel, so no layer shows a part of its neighbor.
        let widths = texts.map { ($0.size().width * scale).rounded(.up) / scale }
        let totalWidth = widths.reduce(0, +)

        var x: CGFloat = 0
        let cells = widths.map { width in
            defer { x += width }
            return Cell(width: width, contentsRect: CGRect(x: x / totalWidth, y: 0, width: width / totalWidth, height: 1))
        }
        self.scale = scale
        self.labels = Array(cells.prefix(labels.count))
        self.digits = Dictionary(uniqueKeysWithValues: zip(digits, cells.dropFirst(labels.count)))

        let context = CGContext(
            data: nil, width: Int(totalWidth * scale), height: Int(Self.height * scale), bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        guard let context else {
            image = nil
            return
        }
        context.scaleBy(x: scale, y: scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        x = 0
        for (index, text) in texts.enumerated() {
            let isLabel = index < labels.count
            let baseline = isLabel ? Self.labelBaseline : Self.digitBaseline
            text.draw(at: NSPoint(x: x, y: baseline + (isLabel ? labelFont : digitFont).descender))
            x += widths[index]
        }
        NSGraphicsContext.restoreGraphicsState()
        context.setBlendMode(.sourceIn)
        context.setFillColor(NSColor.labelColor.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: totalWidth, height: Self.height))
        image = context.makeImage()
    }

    func width(of text: String) -> CGFloat {
        text.reduce(0) { $0 + (digits[$1]?.width ?? 0) }
    }
}
