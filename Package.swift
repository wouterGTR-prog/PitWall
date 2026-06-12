// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PitWall",
    platforms: [
        .macOS("14.4")
    ],
    targets: [
        .executableTarget(
            name: "PitWall",
            path: "Sources/PitWall"
        )
    ]
)
