// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LiteNetBox",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LiteNetBox", targets: ["LiteNetBox"])
    ],
    targets: [
        .executableTarget(
            name: "LiteNetBox",
            path: "Sources/LiteNetBox"
        )
    ]
)
