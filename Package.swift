// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Statbar",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "StatbarCore", swiftSettings: optimizeForSize),
        .executableTarget(name: "Statbar", dependencies: ["StatbarCore"], swiftSettings: optimizeForSize),
        .testTarget(name: "StatbarTests", dependencies: ["Statbar", "StatbarCore"]),
    ],
    swiftLanguageModes: [.v6]
)

var optimizeForSize: [SwiftSetting] {
    [.unsafeFlags(["-Osize"], .when(configuration: .release))]
}
