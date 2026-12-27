// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TiBaBaCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "TiBaBaCore", targets: ["TiBaBaCore"])],
    targets: [
        .target(name: "TiBaBaCore", resources: [.process("Resources")]),
        .testTarget(name: "TiBaBaCoreTests", dependencies: ["TiBaBaCore"]),
    ],
    swiftLanguageModes: [.v5]
)
