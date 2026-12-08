// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LumaKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "LumaKit", targets: ["LumaKit"])
    ],
    targets: [
        .target(name: "LumaKit"),
        .testTarget(name: "LumaKitTests", dependencies: ["LumaKit"])
    ]
)
