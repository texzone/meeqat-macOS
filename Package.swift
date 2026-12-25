// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Meeqat",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "MeeqatCore",
            targets: ["MeeqatCore"]
        ),
        .executable(
            name: "Meeqat",
            targets: ["MeeqatApp"]
        ),
    ],
    targets: [
        .target(
            name: "MeeqatCore",
            resources: [
                .copy("Resources/cities.db"),
                .copy("Resources/Audio"),
                .copy("Resources/Waveforms"),
                .copy("Resources/Scenes"),
                .copy("Resources/Fonts"),
                .copy("Resources/Licenses"),
                .copy("Resources/Localizations"),
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText"),
                .linkedFramework("ImageIO"),
                .linkedFramework("AppKit"),
            ]
        ),
        .executableTarget(
            name: "MeeqatApp",
            dependencies: ["MeeqatCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("EventKit"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("AVFoundation"),
            ]
        ),
        .testTarget(
            name: "MeeqatCoreTests",
            dependencies: ["MeeqatCore"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
