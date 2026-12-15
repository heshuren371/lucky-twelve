// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LuckyTwelve",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "LuckyTwelve", targets: ["LuckyTwelveApp"]),
        .executable(name: "LuckyTwelve3D", targets: ["LuckyTwelve3DApp"]),
        .library(name: "LuckyTwelveCore", targets: ["LuckyTwelveCore"])
    ],
    dependencies: [
        .package(path: "Vendor/box2d")
    ],
    targets: [
        .target(
            name: "LuckyTwelveCore",
            dependencies: [.product(name: "box2d", package: "box2d")]
        ),
        .executableTarget(
            name: "LuckyTwelveApp",
            dependencies: ["LuckyTwelveCore"],
            resources: [.process("Resources")]
        ),
        .executableTarget(
            name: "LuckyTwelve3DApp",
            dependencies: ["LuckyTwelveCore"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "LuckyTwelveCoreTests", dependencies: ["LuckyTwelveCore"])
    ]
)
