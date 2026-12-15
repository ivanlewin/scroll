// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Scroll",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Scroll", path: "Sources/Scroll")
    ],
    swiftLanguageModes: [.v5]
)
