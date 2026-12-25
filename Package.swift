// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "Buds3ProBattery",
    platforms: [
        .iOS(.v16),
    ],
    products: [
        .library(
            name: "Buds3ProBattery",
            targets: ["Buds3ProBattery"]
        ),
    ],
    targets: [
        .target(
            name: "Buds3ProBattery",
            path: "Sources",
            exclude: ["Info.plist"]
        ),
    ]
)
