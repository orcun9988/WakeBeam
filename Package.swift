// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WakeCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "WakeCore", targets: ["WakeCore"])],
    targets: [
        .target(name: "WakeCore"),
        .testTarget(name: "WakeCoreTests", dependencies: ["WakeCore"]),
    ]
)
