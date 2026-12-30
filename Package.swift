// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "iFanPaste",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "iFanPasteCore",
            targets: ["iFanPasteCore"]
        ),
        .executable(
            name: "iFanPaste",
            targets: ["iFanPaste"]
        )
    ],
    targets: [
        .target(
            name: "iFanPasteCore",
            path: "Sources/iFanPasteCore"
        ),
        .executableTarget(
            name: "iFanPaste",
            dependencies: ["iFanPasteCore"],
            path: "Sources/iFanPaste",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("IOKit"),
                .linkedFramework("Security"),
                .linkedFramework("CryptoKit"),
                .linkedFramework("CloudKit"),
                .linkedFramework("LocalAuthentication"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "iFanPasteTests",
            dependencies: ["iFanPasteCore"],
            path: "Tests/iFanPasteTests"
        )
    ]
)
