import LintTrapKit
import SwiftUI
import os

/// The treemap half of Explore, drawn with `Canvas`. Click selects, double click opens a folder.
struct ExploreTreemap: View {
    let navigator: ExploreNavigator
    let onPrimaryAction: (SizeNode) -> Void

    private static let log = Logger(subsystem: "dev.tokenlaundry.linttrap", category: "explore")

    var body: some View {
        GeometryReader { proxy in
            let tiles = navigator.tiles(in: proxy.size)
            let selectedID = navigator.selectedID
            Canvas(rendersAsynchronously: false) { context, _ in
                let start = ContinuousClock.now
                Self.draw(tiles, selectedID: selectedID, in: &context)
                let elapsed = ContinuousClock.now - start
                Self.log.debug("draw: \(tiles.count) tiles in \(Double(elapsed.components.attoseconds) / 1e15 + Double(elapsed.components.seconds) * 1000) ms")
            }
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture(count: 2)
                    .onEnded { value in
                        guard let tile = ExploreTileBuilder.hit(tiles, at: value.location) else { return }
                        navigator.select(tile)
                        if let node = tile.node { onPrimaryAction(node) }
                    }
                    .exclusively(
                        before: SpatialTapGesture()
                            .onEnded { value in
                                if let tile = ExploreTileBuilder.hit(tiles, at: value.location) {
                                    navigator.select(tile)
                                } else {
                                    navigator.selectedID = nil
                                }
                            })
            )
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Treemap of \(navigator.current.url.lastPathComponent)")
            .accessibilityChildren {
                ForEach(tiles) { tile in
                    Rectangle()
                        .frame(width: tile.rect.width, height: tile.rect.height)
                        .position(x: tile.rect.midX, y: tile.rect.midY)
                        .accessibilityLabel(Self.accessibilityLabel(for: tile))
                        .accessibilityAddTraits(tile.id == selectedID ? [.isButton, .isSelected] : .isButton)
                        .accessibilityAction { navigator.select(tile) }
                }
            }
        }
        .frame(minWidth: 240, minHeight: 200)
    }

    // MARK: Drawing

    static func fill(for tile: ExploreTile) -> Color {
        switch tile.tier {
        case .safe: Tier.safe.color.opacity(tile.level == 1 ? 0.45 : 0.6)
        case .review: Tier.review.color.opacity(tile.level == 1 ? 0.45 : 0.6)
        case .manual, nil:
            if let index = tile.colorIndex {
                if case .other = tile.content {
                    ExplorePalette.color(index).opacity(0.14)
                } else {
                    ExplorePalette.color(index).opacity(tile.level == 1 ? 0.28 : 0.5)
                }
            } else {
                Color.gray.opacity(0.12)
            }
        }
    }

    private static func draw(_ tiles: [ExploreTile], selectedID: String?, in context: inout GraphicsContext) {
        let separator = Color(nsColor: .windowBackgroundColor)
        var selectedRect: CGRect?

        for tile in tiles {
            let rect = tile.rect.insetBy(dx: 0.5, dy: 0.5)
            guard rect.width > 0, rect.height > 0 else { continue }
            let shape = Path(rect)
            context.fill(shape, with: .color(fill(for: tile)))
            context.stroke(shape, with: .color(separator), lineWidth: 1)
            if tile.id == selectedID { selectedRect = rect }

            // Folders with children inside label their header strip; other tiles label their top.
            let labelRect = (tile.headerRect ?? rect).insetBy(dx: 4, dy: 2)
            guard labelRect.width >= 28, labelRect.height >= 11 else { continue }
            if tile.level == 2, rect.height < 18 { continue }
            drawLabel(for: tile, in: labelRect, context: &context)
        }

        if let selectedRect {
            let ring = Path(selectedRect.insetBy(dx: 1, dy: 1))
            context.stroke(ring, with: .color(.accentColor), lineWidth: 3)
        }
    }

    /// A label is drawn only whole or cut at a character with an ellipsis, never through a glyph.
    /// The size goes first when name and size do not both fit, then the name is shortened, and
    /// a tile with room for fewer than `minimumLabelCharacters` gets no label.
    private static func drawLabel(for tile: ExploreTile, in rect: CGRect, context: inout GraphicsContext) {
        let font: Font = tile.level == 1 ? .caption.weight(.semibold) : .caption2
        func name(_ string: String) -> Text { Text(string).font(font).foregroundStyle(.primary) }
        let size = Text("  " + ByteFormat.string(tile.bytes)).font(font).foregroundStyle(.secondary)
        func fits(_ text: Text) -> GraphicsContext.ResolvedText? {
            let resolved = context.resolve(text)
            let measured = resolved.measure(in: CGSize(width: CGFloat.greatestFiniteMagnitude, height: rect.height))
            return measured.width <= rect.width && measured.height <= rect.height + 2 ? resolved : nil
        }

        var label: GraphicsContext.ResolvedText?
        if rect.width >= 110 { label = fits(name(tile.name) + size) }
        if label == nil { label = fits(name(tile.name)) }
        if label == nil {
            var count = tile.name.count - 1
            // Each step drops a quarter of what is left, so a long name takes a few tries.
            while label == nil, count >= minimumLabelCharacters {
                label = fits(name(String(tile.name.prefix(count)) + "\u{2026}"))
                count = min(count - 1, count * 3 / 4)
            }
        }
        guard let label else { return }
        context.draw(label, at: CGPoint(x: rect.minX, y: rect.minY), anchor: .topLeading)
    }

    /// Fewest characters of a name worth showing before the ellipsis.
    static let minimumLabelCharacters = 3

    private static func accessibilityLabel(for tile: ExploreTile) -> String {
        var parts = [tile.name, ByteFormat.string(tile.bytes)]
        if let tier = tile.tier, tier != .manual { parts.append("\(tier.title) rule match") }
        if tile.level == 2, let node = tile.node {
            parts.append("in \(node.url.deletingLastPathComponent().lastPathComponent)")
        }
        return parts.joined(separator: ", ")
    }
}
