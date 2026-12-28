// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PingBoxRev",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "PingBoxRev", targets: ["PingBoxRev"])
    ],
    targets: [
        .executableTarget(
            name: "PingBoxRev",
            path: "Sources/PingBoxRev"
        )
    ]
)
