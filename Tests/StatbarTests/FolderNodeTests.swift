import StatbarCore
import Testing

struct FolderNodeTests {
    private func leaf(_ name: String, _ bytes: UInt64) -> FolderNode {
        FolderNode(name: name, bytes: bytes, children: [], unreadableCount: 0)
    }

    private func tree(_ sizes: [(String, UInt64)], looseFiles: UInt64, limits: FolderTreeBuilder.Limits) -> FolderNode? {
        var builder = FolderTreeBuilder(limits: limits)
        builder.enterFolder()
        builder.add(bytes: looseFiles)
        for (name, bytes) in sizes {
            builder.enterFolder()
            builder.add(bytes: bytes)
            _ = builder.leaveFolder { name }
        }
        return builder.leaveFolder { "root" }
    }

    @Test func sortsFoldersBySizeAndFoldsTheRestIntoOther() throws {
        let root = try #require(tree(
            [("small", 10), ("big", 90), ("middle", 40), ("b", 20), ("a", 20)], looseFiles: 5,
            limits: .init(childrenPerFolder: 3, minimumBytes: 0)
        ))
        #expect(root.children.map(\.name) == ["big", "middle", "a"])
        #expect(root.bytes == 185)
        #expect(root.otherBytes == 185 - 90 - 40 - 20)
    }

    @Test func foldsFoldersBelowTheMinimumIntoOther() throws {
        let root = try #require(tree(
            [("tiny", 9), ("kept", 10)], looseFiles: 0, limits: .init(childrenPerFolder: 3, minimumBytes: 10)
        ))
        #expect(root.children.map(\.name) == ["kept"])
        #expect(root.otherBytes == 9)
    }

    @Test func countsUnreadableFoldersBelowAFoldedFolder() throws {
        var builder = FolderTreeBuilder(limits: .init(childrenPerFolder: 3, minimumBytes: 10))
        builder.enterFolder()
        builder.enterFolder()
        builder.addUnreadable()
        #expect(builder.leaveFolder { "locked" } == nil)
        let root = try #require(builder.leaveFolder { "root" })
        #expect(root.children.isEmpty)
        #expect(root.unreadableCount == 1)
    }

    @Test func theTrailGoesDownAndBackUp() throws {
        let inner = leaf("inner", 1)
        let outer = FolderNode(name: "outer", bytes: 1, children: [inner], unreadableCount: 0)
        let home = FolderNode(name: "me", bytes: 1, children: [outer], unreadableCount: 0)
        let top = FolderTrail(root: home, path: "/Users/me")
        let deep = top.opening(outer).opening(inner)
        #expect(deep.path == "/Users/me/outer/inner")
        #expect(deep.current == inner)
        #expect(deep.parent == top.opening(outer))
        #expect(deep.parent?.parent == top)
        #expect(top.parent == nil)
        #expect(FolderTrail(root: home, path: "/").path(of: outer) == "/outer")
    }
}
