// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Purr",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "Purr", linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("IOKit")])]
)
