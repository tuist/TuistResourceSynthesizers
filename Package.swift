// swift-tools-version:6.1
import PackageDescription

let package = Package(
    name: "TuistResourceSynthesizers",
    platforms: [.macOS(.v12)],
    products: [
        .plugin(name: "TuistResourceSynthesizersPlugin", targets: ["TuistResourceSynthesizersPlugin"]),
        .executable(name: "tuist-resource-synthesizer", targets: ["tuist-resource-synthesizer"]),
        .library(name: "TuistResourceSynthesizers", targets: ["TuistResourceSynthesizers"]),
    ],
    dependencies: [
        .package(url: "https://github.com/tuist/SwiftGenKit.git", from: "7.0.0"),
        .package(url: "https://github.com/SwiftGen/StencilSwiftKit.git", exact: "2.10.1"),
        .package(url: "https://github.com/stencilproject/Stencil.git", exact: "0.15.1"),
        .package(url: "https://github.com/kylef/PathKit.git", from: "1.0.1"),
    ],
    targets: [
        .target(
            name: "TuistResourceSynthesizers",
            dependencies: [
                .product(name: "SwiftGenKit", package: "SwiftGenKit"),
                .product(name: "StencilSwiftKit", package: "StencilSwiftKit"),
                .product(name: "Stencil", package: "Stencil"),
                .product(name: "PathKit", package: "PathKit"),
            ]
        ),
        .executableTarget(
            name: "tuist-resource-synthesizer",
            dependencies: ["TuistResourceSynthesizers"]
        ),
        .plugin(
            name: "TuistResourceSynthesizersPlugin",
            capability: .buildTool(),
            dependencies: ["tuist-resource-synthesizer"]
        ),
        .testTarget(
            name: "TuistResourceSynthesizersTests",
            dependencies: ["TuistResourceSynthesizers"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
