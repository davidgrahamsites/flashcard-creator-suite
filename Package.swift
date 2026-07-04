// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "FlashcardCreatorSuite",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "FlashcardCreatorSuite", targets: ["FlashcardCreatorSuite"])
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.20")
    ],
    targets: [
        .target(
            name: "FlashcardSuiteCore",
            dependencies: [
                .product(name: "ZIPFoundation", package: "ZIPFoundation")
            ]
        ),
        .executableTarget(
            name: "FlashcardCreatorSuite",
            dependencies: ["FlashcardSuiteCore"],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "FlashcardSuiteTests",
            dependencies: [
                "FlashcardSuiteCore",
                .product(name: "ZIPFoundation", package: "ZIPFoundation")
            ]
        )
    ]
)
