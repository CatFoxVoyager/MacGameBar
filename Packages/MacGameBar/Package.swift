// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacGameBar",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(name: "MacGameBarCore", targets: ["MacGameBarCore"]),
        .library(name: "MacGameBarMacOS", targets: ["MacGameBarMacOS"]),
        .library(name: "MacGameBarUI", targets: ["MacGameBarUI"]),
        .executable(name: "MacGameBar", targets: ["MacGameBarApp"])
    ],
    dependencies: [],
    targets: [
        .target(
            name: "MacGameBarCore",
            path: "Sources/MacGameBarCore"
        ),
        .target(
            name: "MacGameBarMacOS",
            dependencies: ["MacGameBarCore"],
            path: "Sources/MacGameBarMacOS",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreHaptics"),
                .linkedFramework("GameController"),
                .linkedFramework("IOKit"),
                .linkedFramework("ImageIO"),
                .linkedFramework("Network"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("WebKit")
            ]
        ),
        .target(
            name: "MacGameBarUI",
            dependencies: ["MacGameBarCore", "MacGameBarMacOS"],
            path: "Sources/MacGameBarUI",
            resources: [
                .process("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        ),
        .executableTarget(
            name: "MacGameBarApp",
            dependencies: ["MacGameBarCore", "MacGameBarMacOS", "MacGameBarUI"],
            path: "Sources/MacGameBarApp"
        ),
        .testTarget(
            name: "MacGameBarCoreTests",
            dependencies: ["MacGameBarCore"],
            path: "Tests/MacGameBarCoreTests"
        )
    ]
)
