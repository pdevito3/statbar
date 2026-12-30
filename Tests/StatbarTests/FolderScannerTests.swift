import Foundation
@testable import Statbar
import StatbarCore
import Testing

/// Each test scans a tree that it makes in a temporary folder.
final class FolderScannerTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "statbar-\(UUID().uuidString)")
    private let everything = FolderTreeBuilder.Limits(childrenPerFolder: 20, minimumBytes: 0)

    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        chmod(root.appending(path: "locked").path, 0o700)
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ kilobytes: Int, to path: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data((0..<kilobytes * 1024).map { _ in UInt8.random(in: 0...255) }).write(to: url)
    }

    private func scan() async -> FolderNode? {
        for await event in FolderScanner.scan(path: root.path, limits: everything) {
            if case .finished(let tree) = event { return tree }
        }
        return nil
    }

    @Test func sumsEachFolderAndSortsBySize() async throws {
        try write(64, to: "small/a")
        try write(128, to: "large/deep/b")
        try write(64, to: "large/c")
        try write(16, to: "loose")
        let tree = try #require(await scan())
        #expect(tree.name == root.lastPathComponent)
        #expect(tree.children.map(\.name) == ["large", "small"])
        #expect(tree.children.map(\.bytes) == [192 * 1024, 64 * 1024])
        #expect(tree.children[0].children.map(\.name) == ["deep"])
        #expect(tree.otherBytes == 16 * 1024)
        #expect(tree.unreadableCount == 0)
    }

    @Test func countsAHardLinkOnce() async throws {
        try write(64, to: "a/file")
        try FileManager.default.linkItem(at: root.appending(path: "a/file"), to: root.appending(path: "link"))
        #expect(try #require(await scan()).bytes == 64 * 1024)
    }

    @Test func doesNotFollowASymlink() async throws {
        try write(64, to: "real/file")
        try FileManager.default.createSymbolicLink(
            at: root.appending(path: "alias"), withDestinationURL: root.appending(path: "real")
        )
        let tree = try #require(await scan())
        #expect(tree.bytes == 64 * 1024)
        #expect(tree.children.map(\.name) == ["real"])
    }

    @Test func countsAFolderThatItCannotRead() async throws {
        try write(64, to: "locked/hidden")
        try write(64, to: "open/file")
        chmod(root.appending(path: "locked").path, 0)
        let tree = try #require(await scan())
        #expect(tree.unreadableCount == 1)
        #expect(tree.bytes == 64 * 1024)
    }

    @Test func aMissingFolderFails() async {
        var events: [String] = []
        for await event in FolderScanner.scan(path: root.path + "-missing") { events.append("\(event)") }
        #expect(events == ["failed"])
    }

    @Test func aCancelledScanGivesNoResult() async throws {
        for index in 0..<600 { try write(0, to: "files/\(index)") }
        let path = root.path
        let gate = AsyncStream<Void>.makeStream()
        let scan = Task {
            for await _ in gate.stream { break }
            for await event in FolderScanner.scan(path: path) {
                if case .finished = event { return true }
            }
            return false
        }
        scan.cancel()
        gate.continuation.finish()
        #expect(await scan.value == false)
    }
}
