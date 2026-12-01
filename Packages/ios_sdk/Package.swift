// swift-tools-version:5.5

import PackageDescription

let package = Package(
    name: "AdjustSdk",
    platforms: [
        .iOS(.v12),
        .tvOS(.v12)
    ],
    products: [
        .library(name: "AdjustSdk", targets: ["AdjustSdk"]),
        .library(name: "AdjustUnsigned", targets: ["AdjustUnsigned"]),
        .library(name: "AdjustWebBridge", targets: ["AdjustWebBridge", "AdjustSdk"])
    ],
    dependencies: [
        .package(path: "../adjust_signature_sdk")
    ],
    targets: [
        .target(
            name: "AdjustSdk",
            dependencies: [
                .product(name: "AdjustSignature", package: "adjust_signature_sdk")
            ],
            path: "Adjust",
            resources: [
                .copy("PrivacyInfo.xcprivacy"),
            ],
            cSettings: [
                .headerSearchPath(""),
                .headerSearchPath("Internal")
            ]
        ),
        .target(
            name: "AdjustUnsigned",
            path: "AdjustUnsigned",
            resources: [
                .copy("PrivacyInfo.xcprivacy"),
            ],
            cSettings: [
                .headerSearchPath(""),
                .headerSearchPath("Internal")
            ]
        ),
        .target(
            name: "AdjustWebBridge",
            path: "AdjustBridge",
            cSettings: [
                .headerSearchPath(""),
                .headerSearchPath("../Adjust/include"),
            ]
        )
    ]
)
