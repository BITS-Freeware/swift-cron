// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "swift-cron",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "Cron", targets: ["Cron"]),
    ],
    targets: [
        .target(
            name: "Cron",
            path: "Sources/Cron"
        ),
        .executableTarget(
            name: "CronBench",
            dependencies: ["Cron"],
            path: "Sources/CronBench"
        ),
        .testTarget(
            name: "CronTests",
            dependencies: ["Cron"],
            path: "Tests",
            resources: [
                .copy("Conformance"),
            ]
        ),
    ]
)
