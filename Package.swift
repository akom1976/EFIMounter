// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "EFIMounter",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "EFIMounter",
            path: "Sources/EFIMounter"
        ),
        .testTarget(name: "EFIMounterTests", dependencies: ["EFIMounter"])
    ]
)
