/// A scanned folder. The path is not stored, because a scan holds thousands of folders. `FolderTrail` builds it.
public struct FolderNode: Equatable, Sendable {
    public let name: String
    public let bytes: UInt64
    /// The largest subfolders, largest first.
    public let children: [FolderNode]
    /// The folders that could not be read, in this folder and below it.
    public let unreadableCount: Int

    /// Files in this folder, and the subfolders that are not in `children`.
    public var otherBytes: UInt64 {
        bytes.subtractingOrZero(children.reduce(0) { $0 + $1.bytes })
    }

    public init(name: String, bytes: UInt64, children: [FolderNode], unreadableCount: Int) {
        self.name = name
        self.bytes = bytes
        self.children = children
        self.unreadableCount = unreadableCount
    }
}

/// Builds a `FolderNode` tree from a depth-first walk. It keeps only the folders that a list can show.
public struct FolderTreeBuilder: Sendable {
    public struct Limits: Sendable {
        public let childrenPerFolder: Int
        public let minimumBytes: UInt64

        public init(childrenPerFolder: Int, minimumBytes: UInt64) {
            self.childrenPerFolder = childrenPerFolder
            self.minimumBytes = minimumBytes
        }

        public static let standard = Limits(childrenPerFolder: 20, minimumBytes: 1_000_000)
    }

    private struct OpenFolder {
        var bytes: UInt64 = 0
        var unreadable = 0
        var children: [FolderNode] = []
    }

    private let limits: Limits
    private var open: [OpenFolder] = []
    public private(set) var totalBytes: UInt64 = 0

    public init(limits: Limits = .standard) {
        self.limits = limits
    }

    public mutating func enterFolder() {
        open.append(OpenFolder())
    }

    public mutating func add(bytes: UInt64) {
        guard !open.isEmpty else { return }
        open[open.count - 1].bytes += bytes
        totalBytes += bytes
    }

    public mutating func addUnreadable() {
        guard !open.isEmpty else { return }
        open[open.count - 1].unreadable += 1
    }

    /// Closes the current folder. Returns the finished tree when that was the root.
    public mutating func leaveFolder(name: () -> String) -> FolderNode? {
        guard let folder = open.popLast() else { return nil }
        guard !open.isEmpty else { return node(folder, name: name()) }

        open[open.count - 1].bytes += folder.bytes
        open[open.count - 1].unreadable += folder.unreadable
        if folder.bytes >= limits.minimumBytes {
            open[open.count - 1].children.append(node(folder, name: name()))
        }
        return nil
    }

    private func node(_ folder: OpenFolder, name: String) -> FolderNode {
        let sorted = folder.children.sorted { ($1.bytes, $0.name) < ($0.bytes, $1.name) }
        return FolderNode(
            name: name,
            bytes: folder.bytes,
            children: Array(sorted.prefix(limits.childrenPerFolder)),
            unreadableCount: folder.unreadable
        )
    }
}

/// The folders that the user opened, from the scanned folder down to the one on screen.
public struct FolderTrail: Equatable, Sendable {
    public let current: FolderNode
    public let path: String
    private let ancestors: [FolderNode]
    private let ancestorPaths: [String]

    public init(root: FolderNode, path: String) {
        self.init(current: root, path: path, ancestors: [], ancestorPaths: [])
    }

    private init(current: FolderNode, path: String, ancestors: [FolderNode], ancestorPaths: [String]) {
        self.current = current
        self.path = path
        self.ancestors = ancestors
        self.ancestorPaths = ancestorPaths
    }

    public func path(of child: FolderNode) -> String {
        path == "/" ? "/" + child.name : path + "/" + child.name
    }

    public func opening(_ child: FolderNode) -> FolderTrail {
        FolderTrail(
            current: child, path: path(of: child),
            ancestors: ancestors + [current], ancestorPaths: ancestorPaths + [path]
        )
    }

    /// `nil` at the scanned folder.
    public var parent: FolderTrail? {
        guard let folder = ancestors.last, let folderPath = ancestorPaths.last else { return nil }
        return FolderTrail(
            current: folder, path: folderPath,
            ancestors: ancestors.dropLast(), ancestorPaths: ancestorPaths.dropLast()
        )
    }
}
