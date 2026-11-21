// swift-tools-version: 6.2

import PackageDescription

// Wie in den Apps: Main Actor als Standard und „Approachable Concurrency“.
let swiftSettings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances")
]

let package = Package(
    name: "MarkdownEditorKit",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MarkdownEditorKit", targets: ["MarkdownEditorKit"])
    ],
    targets: [
        .target(name: "MarkdownEditorKit", swiftSettings: swiftSettings),
        .testTarget(
            name: "MarkdownEditorKitTests",
            dependencies: ["MarkdownEditorKit"],
            resources: [.copy("Fixtures")],
            swiftSettings: swiftSettings
        )
    ],
    swiftLanguageModes: [.v5]
)
