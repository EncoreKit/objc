// swift-tools-version: 5.9
//
// Swift Package Manager manifest. EncoreObjC installs through SPM or CocoaPods
// (`EncoreObjC.podspec`); both compile the same sources against the same EncoreKit.
//
// The EncoreKit version is pinned in `config/sdk-versions.json`; this manifest
// mirrors that pin (`scripts/release/sync-native-sdk.sh` updates both).
//
import PackageDescription

let package = Package(
    name: "EncoreObjC",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "EncoreObjC", targets: ["EncoreObjC"])
    ],
    dependencies: [
        .package(url: "https://github.com/EncoreKit/ios-sdk-binary", exact: "2.12.0")
    ],
    targets: [
        .target(
            name: "EncoreObjC",
            dependencies: [
                .product(name: "Encore", package: "ios-sdk-binary")
            ],
            path: "Sources/EncoreObjC"
        ),
        // Swift tests of the result mapping and the purchase adapter (internal types).
        // The Obj-C surface is tested in example/EncoreObjCExampleTests.
        .testTarget(
            name: "EncoreObjCTests",
            dependencies: ["EncoreObjC"],
            path: "Tests/EncoreObjCTests"
        )
    ]
)
