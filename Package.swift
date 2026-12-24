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
    targets: [
        .executableTarget(
            name: "NotchAIQuota",
            path: "Sources/NotchAIQuota",
            linkerSettings: [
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
