import AppKit
import StatbarCore
import SwiftUI

/// Everything scrolls together, because the number of volumes and folders is not known.
struct StorageDetailView: View {
    let model: StatsModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // A subfolder gets the whole height for its list.
                if !model.isInSubfolder {
                    CaptionRow(model.caption(for: .storage)).accessibilityIdentifier("storage.caption")
                    volumes
                    Divider()
                }
                scan
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.vertical, 10)
        }
        .id(folderPath)
    }

    /// A new folder starts at the top of the list.
    private var folderPath: String? {
        if case .finished(let trail) = model.scan { trail.path } else { nil }
    }

    @ViewBuilder private var volumes: some View {
        switch model.volumes {
        case .value(let volumes):
            VStack(spacing: 10) {
                ForEach(volumes) { VolumeRow(volume: $0) }
            }
        case .waiting:
            // The startup volume is already known, so its row does not wait for a slow network volume.
            if let startup = model.startupVolume.value {
                VolumeRow(volume: startup)
            } else {
                MessageText("Reading volumes...")
            }
        case .unavailable:
            MessageText("Volumes are not available.")
        }
    }

    @ViewBuilder private var scan: some View {
        switch model.scan {
        case .idle:
            scanPrompt("Find the folders that use the most space.")
        case .cancelled:
            scanPrompt("The scan was cancelled.")
        case .failed:
            scanPrompt("The home folder could not be scanned.")
        case .scanning(let progress):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Scanning home folder...").font(.system(size: 12))
                    Text("\(Format.count(progress.items, "item", "items")), \(Format.storage(progress.bytes))")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("storage.scan.progress")
                Spacer(minLength: 0)
                Button("Cancel", action: model.cancelScan)
                    .controlSize(.small)
                    .accessibilityIdentifier("storage.scan.cancel")
            }
        case .finished(let trail):
            FolderList(model: model, trail: trail)
        }
    }

    private func scanPrompt(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("storage.scan.message")
            Button("Scan home folder", action: model.startScan)
                .accessibilityIdentifier("storage.scan.start")
        }
    }
}

private struct VolumeRow: View {
    let volume: VolumeUsage

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(volume.name).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 8)
                Text("\(Format.storage(volume.used)) of \(Format.storage(volume.total))")
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            .font(.system(size: 12))
            UsageBar(parts: [UsageBar.Part(fraction: volume.usedFraction, color: .storage)]).frame(height: 6)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("storage.volume.\(volume.path)")
    }
}

/// The folder on screen and its largest subfolders. The header goes up one folder, or starts a new scan at the top.
private struct FolderList: View {
    let model: StatsModel
    let trail: FolderTrail

    var body: some View {
        let folder = trail.current
        let isTop = trail.parent == nil
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if !isTop {
                    BackButton(title: "Back", action: model.leaveFolder)
                        .accessibilityIdentifier("storage.folder.back")
                        .padding(.leading, -6)
                }
                Text(isTop ? "Home folder" : folder.name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(trail.path)
                    .accessibilityIdentifier("storage.folder.title")
                Spacer(minLength: 0)
                if isTop {
                    Button("Scan again", action: model.startScan)
                        .controlSize(.small)
                        .accessibilityIdentifier("storage.scan.again")
                }
                Text(Format.storage(folder.bytes))
                    .font(.system(size: 12).monospacedDigit())
                    .fixedSize()
                    .accessibilityIdentifier("storage.folder.size")
                RevealButton(path: trail.path, name: folder.name)
            }

            LazyVStack(spacing: 0) {
                ForEach(folder.children, id: \.name) { child in
                    HStack(spacing: 6) {
                        Button { model.open(child) } label: { FolderRow(folder: child, parentBytes: folder.bytes) }
                            .buttonStyle(RowButtonStyle())
                            .accessibilityLabel(child.name)
                            .accessibilityValue(Format.storage(child.bytes))
                            .accessibilityIdentifier("storage.folder.\(child.name)")
                        RevealButton(path: trail.path(of: child), name: child.name)
                    }
                }
                ValueRow(title: "Files and other folders", value: Format.storage(folder.otherBytes))
                    .padding(.leading, 6)
                    .padding(.trailing, 47)
                    .frame(height: 28)
                    .accessibilityIdentifier("storage.other")
            }
            .padding(.leading, -6)

            if folder.unreadableCount > 0 {
                Text("\(Format.count(folder.unreadableCount, "item", "items")) could not be read")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("storage.unreadable")
            }
        }
    }
}

private struct FolderRow: View {
    let folder: FolderNode
    let parentBytes: UInt64

    var body: some View {
        HStack(spacing: 8) {
            Text(folder.name).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 0)
            UsageBar(parts: [
                UsageBar.Part(fraction: Double(folder.bytes) / Double(max(1, parentBytes)), color: .storage)
            ])
            .frame(width: 48, height: 5)
            Text(Format.storage(folder.bytes)).monospacedDigit().frame(width: 58, alignment: .trailing)
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .font(.system(size: 12))
        .padding(.horizontal, 6)
        .frame(height: 28)
    }
}

private struct RevealButton: View {
    let path: String
    let name: String

    var body: some View {
        Button {
            NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)])
        } label: {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).frame(width: 20, height: 20)
        }
        .buttonStyle(RowButtonStyle())
        .foregroundStyle(.secondary)
        .help("Reveal in Finder")
        .accessibilityLabel("Reveal \(name) in Finder")
        .accessibilityIdentifier("storage.reveal.\(name)")
    }
}
