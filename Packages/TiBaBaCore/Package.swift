// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TiBaBaCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "TiBaBaCore", targets: ["TiBaBaCore"])],
    targets: [
        .target(name: "TiBaBaCore", resources: [.process("Resources")]),
        .testTarget(name: "TiBaBaCoreTests", dependencies: ["TiBaBaCore"]),
    ]
)
