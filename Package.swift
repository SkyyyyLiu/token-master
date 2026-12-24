// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchAIQuota",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "NotchAIQuota", targets: ["NotchAIQuota"])
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")
    ],
    targets: [
        .executableTarget(
            name: "NotchAIQuota",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/NotchAIQuota",
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
                .linkedLibrary("sqlite3"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Security"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(name: "NotchAIQuotaTests", dependencies: ["NotchAIQuota"])
    ]
)
