// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KeyboardCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "KeyboardCore", targets: ["KeyboardCore", "KeyboardUI"])],
    targets: [
        .target(name: "KeyboardCore", resources: [.copy("Resources/words.txt"), .copy("Resources/emoji.txt"), .copy("Resources/bigrams.bin"), .copy("Resources/blocked.txt")]),
        .target(name: "KeyboardUI", dependencies: ["KeyboardCore"]),
        .testTarget(name: "KeyboardCoreTests", dependencies: ["KeyboardCore"]),
    ]
)
