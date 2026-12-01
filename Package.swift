// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Atempause",
    defaultLocalization: "de",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Atempause", targets: ["BreakTimer"])],
    targets: [
        .target(name: "BreakTimerCore"),
        .executableTarget(name: "BreakTimer", dependencies: ["BreakTimerCore"]),
        .testTarget(name: "BreakTimerCoreTests", dependencies: ["BreakTimerCore"]),
        .testTarget(name: "BreakTimerAppTests", dependencies: ["BreakTimer"])
    ]
)
