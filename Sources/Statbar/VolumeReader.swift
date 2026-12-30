import Foundation
import StatbarCore

/// Reads volumes off the main actor, because a network volume can take a long time to answer.
enum VolumeReader {
    private static let keys: Set<URLResourceKey> = [
        .volumeLocalizedNameKey, .volumeTotalCapacityKey,
        .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
    ]

    @concurrent
    static func startupVolume() async -> VolumeUsage? {
        autoreleasepool { usage(of: URL(filePath: "/")) }
    }

    /// The volumes that Finder shows.
    @concurrent
    static func visibleVolumes() async -> [VolumeUsage] {
        autoreleasepool {
            let urls = FileManager.default.mountedVolumeURLs(
                includingResourceValuesForKeys: nil, options: .skipHiddenVolumes
            )
            return (urls ?? []).compactMap(usage(of:))
        }
    }

    private static func usage(of url: URL) -> VolumeUsage? {
        guard let values = try? url.resourceValues(forKeys: keys),
              let total = values.volumeTotalCapacity, total > 0
        else { return nil }
        return VolumeUsage(
            path: url.path(percentEncoded: false),
            name: values.volumeLocalizedName ?? url.lastPathComponent,
            total: UInt64(total),
            available: UInt64(max(0, values.volumeAvailableCapacity ?? 0)),
            importantAvailable: UInt64(max(0, values.volumeAvailableCapacityForImportantUsage ?? 0))
        )
    }
}
