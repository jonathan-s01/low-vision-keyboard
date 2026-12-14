// swift-tools-version: 6.0
import PackageDescription

// Tests the app's and the keyboard's decisions on a Mac, without a simulator.
// The folders inside are links to the real files in App, AppTests, Keyboard and KeyboardTests.
let package = Package(
    name: "Checks",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../KeyboardCore")],
    targets: [
        .target(name: "AccessibleKeyboard", dependencies: ["KeyboardCore"]),
        .testTarget(name: "AppTests", dependencies: ["AccessibleKeyboard", "KeyboardCore"]),
        .testTarget(name: "KeyboardChecks", dependencies: ["KeyboardCore"]),
    ]
)
