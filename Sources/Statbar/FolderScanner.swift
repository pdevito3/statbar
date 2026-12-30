import Darwin
import Foundation
import StatbarCore

struct ScanProgress: Equatable, Sendable {
    let items: Int
    let bytes: UInt64
}

enum ScanEvent: Sendable {
    case progress(ScanProgress)
    case finished(FolderNode)
    case failed
}

/// Adds up the allocated size of each folder under a root. It only reads.
enum FolderScanner {
    /// The scan stops when the caller stops the iteration.
    static func scan(path: String, limits: FolderTreeBuilder.Limits = .standard) -> AsyncStream<ScanEvent> {
        // Only the newest event matters. The result is always the last one.
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let task = Task.detached(priority: .utility) {
                let tree = walk(path: path, limits: limits) { continuation.yield(.progress($0)) }
                if !Task.isCancelled { continuation.yield(tree.map(ScanEvent.finished) ?? .failed) }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Returns `nil` when the task is cancelled or the root is not a folder.
    private static func walk(
        path: String, limits: FolderTreeBuilder.Limits, report: (ScanProgress) -> Void
    ) -> FolderNode? {
        // Without this policy, a look into an iCloud folder downloads it. The walk does not suspend,
        // so it stays on this thread, and the thread gets its old policy back.
        let policy = getiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD)
        setiopolicy_np(
            IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, IOPOL_MATERIALIZE_DATALESS_FILES_OFF
        )
        defer { setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, policy) }

        guard let root = strdup(path) else { return nil }
        defer { free(root) }
        var roots: [UnsafeMutablePointer<CChar>?] = [root, nil]
        guard let stream = fts_open(&roots, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return nil }
        defer { fts_close(stream) }

        var builder = FolderTreeBuilder(limits: limits)
        var countedLinks: Set<UInt64> = []
        var device: dev_t?
        var items = 0
        let clock = ContinuousClock()
        var nextReport = clock.now

        while let entry = fts_read(stream) {
            items += 1
            if items.isMultiple(of: 256) {
                if Task.isCancelled { return nil }
                if clock.now >= nextReport {
                    report(ScanProgress(items: items, bytes: builder.totalBytes))
                    nextReport = clock.now + .milliseconds(250)
                }
            }

            switch Int32(entry.pointee.fts_info) {
            case FTS_D:
                let status = entry.pointee.fts_statp.pointee
                if device == nil { device = status.st_dev }
                builder.enterFolder()
                if status.st_dev == device { builder.add(bytes: allocatedBytes(status)) }
                if status.st_flags & UInt32(SF_DATALESS) != 0 { fts_set(stream, entry, FTS_SKIP) }
            case FTS_DP:
                if let tree = builder.leaveFolder(name: { name(of: entry) }) { return tree }
            case FTS_DNR:
                // The folder was entered, and FTS_DNR comes in place of FTS_DP.
                builder.addUnreadable()
                if let tree = builder.leaveFolder(name: { name(of: entry) }) { return tree }
            case FTS_NS, FTS_ERR:
                builder.addUnreadable()
            case FTS_F, FTS_SL, FTS_SLNONE, FTS_DEFAULT:
                let status = entry.pointee.fts_statp.pointee
                guard status.st_nlink <= 1 || countedLinks.insert(status.st_ino).inserted else { break }
                builder.add(bytes: allocatedBytes(status))
            default:
                break
            }
        }
        return nil
    }

    private static func allocatedBytes(_ status: stat) -> UInt64 {
        UInt64(max(0, status.st_blocks)) * 512
    }

    private static func name(of entry: UnsafeMutablePointer<FTSENT>) -> String {
        let path = String(cString: entry.pointee.fts_path)
        return path.split(separator: "/").last.map(String.init) ?? path
    }
}
