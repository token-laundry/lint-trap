import AppKit
import LintTrapKit
import QuickLook
import SwiftUI

/// Treemap and outline over one scan result, with the breadcrumb on top and the actions for
/// the selection below.
struct ExploreView: View {
    let tree: SizeTree
    let findings: [Finding]
    /// True when the tree is sample data with no files behind it.
    let isFakeData: Bool
    /// Breadcrumb name for the scan root.
    let rootTitle: String

    @State private var navigator: ExploreNavigator
    @State private var previewURL: URL?

    init(tree: SizeTree, findings: [Finding], isFakeData: Bool, rootTitle: String) {
        self.tree = tree
        self.findings = findings
        self.isFakeData = isFakeData
        self.rootTitle = rootTitle
        _navigator = State(initialValue: ExploreNavigator(root: tree.root))
    }

    var body: some View {
        VStack(spacing: 0) {
            ExploreBreadcrumb(navigator: navigator, rootTitle: rootTitle)
            Divider()
            HStack(spacing: 0) {
                ExploreTreemap(navigator: navigator, onPrimaryAction: open)
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider()
                ExploreOutline(navigator: navigator, onPrimaryAction: open, onQuickLook: quickLook)
                    .frame(minWidth: 260, idealWidth: 340, maxWidth: 420, maxHeight: .infinity)
            }
            Divider()
            ExploreActionBar(
                navigator: navigator,
                fileUnavailableReason: fileUnavailableReason,
                quickLook: quickLook,
                reveal: reveal
            )
        }
        .quickLookPreview($previewURL)
        .onChange(of: findings, initial: true) { _, newValue in
            navigator.update(findings: newValue)
        }
    }

    // MARK: Actions

    private func open(_ node: SizeNode) {
        if navigator.canOpen(node) {
            navigator.open(node)
        } else if fileUnavailableReason(node) == nil {
            previewURL = node.url
        }
    }

    private func quickLook() {
        guard let node = navigator.selectedNode, fileUnavailableReason(node) == nil else { return }
        previewURL = node.url
    }

    private func reveal() {
        guard let node = navigator.selectedNode, fileUnavailableReason(node) == nil else { return }
        NSWorkspace.shared.activateFileViewerSelecting([node.url])
    }

    /// Why Quick Look and Reveal cannot act on `node`, or nil when they can.
    private func fileUnavailableReason(_ node: SizeNode) -> String? {
        if isFakeData { return "Sample data has no files on disk." }
        if !FileManager.default.fileExists(atPath: node.url.path) { return "This item is no longer on disk." }
        return nil
    }
}

/// Path from the scan root to the current folder. Each part goes back to that folder.
private struct ExploreBreadcrumb: View {
    let navigator: ExploreNavigator
    let rootTitle: String

    var body: some View {
        HStack(spacing: 6) {
            Button("Enclosing Folder", systemImage: "chevron.up") { navigator.goUp() }
                .labelStyle(.iconOnly)
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(!navigator.canGoUp)
                .help("Go to the enclosing folder (Command-Up Arrow)")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(Array(navigator.path.enumerated()), id: \.element.id) { level, node in
                        if level > 0 {
                            Image(systemName: "chevron.compact.right")
                                .foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        let name = level == 0 ? rootTitle : node.url.lastPathComponent
                        if level == navigator.path.count - 1 {
                            Text(name).fontWeight(.semibold)
                                .padding(.horizontal, 4)
                                .accessibilityLabel("Current folder: \(name)")
                        } else {
                            Button(name) { navigator.goBack(toLevel: level) }
                                .buttonStyle(.link)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 4)
                                .accessibilityHint("Goes back to this folder")
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Path")

            Spacer(minLength: 8)
            ByteText(bytes: navigator.current.bytes)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Folder size \(ByteFormat.string(navigator.current.bytes))")
            ExploreLegend()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

/// What the treemap colors mean.
private struct ExploreLegend: View {
    var body: some View {
        HStack(spacing: 10) {
            ForEach([Tier.safe, Tier.review], id: \.self) { tier in
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(tier.color.opacity(0.6)).frame(width: 10, height: 10)
                    Text("\(tier.title) match")
                }
            }
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2).fill(Color.gray.opacity(0.3)).frame(width: 10, height: 10)
                Text("No match")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Colors: green is a Safe rule match, orange a Review rule match, gray no match")
    }
}

/// The selection and what can be done with it.
private struct ExploreActionBar: View {
    let navigator: ExploreNavigator
    let fileUnavailableReason: (SizeNode) -> String?
    let quickLook: () -> Void
    let reveal: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let node = navigator.selectedNode {
                    details(for: node)
                } else {
                    Text("Select an item to see its size and what you can do with it.")
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .layoutPriority(-1)

            // Full labels when there is room, icons only in a narrow window.
            ViewThatFits(in: .horizontal) {
                buttons(for: navigator.selectedNode, iconOnly: false)
                buttons(for: navigator.selectedNode, iconOnly: true)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func details(for node: SizeNode) -> some View {
        HStack(spacing: 8) {
            Image(systemName: node.isDirectory ? "folder" : "doc")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(node.url.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                    if let finding = navigator.finding(for: node) {
                        TierBadge(tier: finding.rule.tier)
                    }
                }
                Text(summary(for: node))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func summary(for node: SizeNode) -> String {
        var parts = [ByteFormat.string(node.bytes)]
        let total = navigator.current.bytes
        if total > 0 {
            // Same number style as ByteFormat, whatever the locale.
            let percent = Double(node.bytes) / Double(total) * 100
            if percent >= 10 {
                parts.append("\(Int(percent.rounded()))% of this folder")
            } else if percent >= 0.1 {
                parts.append(String(format: "%.1f%% of this folder", percent))
            } else {
                parts.append("under 0.1% of this folder")
            }
        }
        if let modified = node.modified {
            parts.append("modified \(modified.formatted(.relative(presentation: .named)))")
        }
        if let finding = navigator.finding(for: node) {
            parts.append("matches \(finding.rule.name)")
        }
        return parts.joined(separator: ", ")
    }

    private func buttons(for node: SizeNode?, iconOnly: Bool) -> some View {
        let reason = node.flatMap(fileUnavailableReason)
        let enabled = node != nil && reason == nil
        let trashReason = "Moving to Trash goes through the delete engine and its confirmation sheet, which this build does not have yet."

        return HStack(spacing: 8) {
            Button("Quick Look", systemImage: "eye", action: quickLook)
                .keyboardShortcut("y", modifiers: .command)
                .disabled(!enabled)
                .help(reason ?? "Preview the selected item (Space or Command-Y)")
            Button("Reveal in Finder", systemImage: "folder", action: reveal)
                .keyboardShortcut("r", modifiers: [.command, .shift])
                .disabled(!enabled)
                .help(reason ?? "Show the selected item in Finder (Shift-Command-R)")
            VStack(alignment: .center, spacing: 1) {
                Button("Move to Trash", systemImage: "trash") {}
                    .disabled(true)
                    .help(trashReason)
                    .accessibilityHint("Not available yet. It needs the delete engine.")
                if !iconOnly {
                    Text("Needs the delete engine")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .labelStyle(iconOnly ? AnyLabelStyle(.iconOnly) : AnyLabelStyle(.titleAndIcon))
    }
}

/// Lets the action bar switch between full labels and icons.
private struct AnyLabelStyle: LabelStyle {
    private let make: (Configuration) -> AnyView

    init(_ style: some LabelStyle) {
        make = { AnyView(style.makeBody(configuration: $0)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        make(configuration)
    }
}
