// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SwitchDefaultApps",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "SwitchDefaultApps"),
        .executableTarget(name: "DoNothing")
    ]
)
