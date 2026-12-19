// swift-tools-version: 6.0
import PackageDescription

// Pin only the CPU kernels used by the two models. See PyTorch's swiftpm-1.6.0 manifest.
let binaries = [
    "executorch": "2145548f7210d2e2e67f9517536659b39f1a3451269df550c1c2326ce5ca679a",
    "backend_xnnpack": "fab4e8af45e8954f4e08c13cf000a208ba33adae974d5b26e1e99f03abecc08d",
    "kernels_optimized": "0ef3114ffe9bc37f4e34d65cc9e55df36fe0be96d558a3aec6f2f0a7bcdecaf7",
    "kleidiai": "b99d9674770c4eb7183c971ed852838a4a9194c909bdb54b28272c4e402d25c3",
    "threadpool": "df8087643fe7dcf2ee9aca9e25157102642eb214173240d28a92d5416ab23edd",
]
let names = binaries.keys.sorted()
let package = Package(
    name: "SwipeRuntime",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "SwipeRuntime", targets: ["SwipeRuntime"])],
    targets: names.map { name in
        .binaryTarget(
            name: name, url: "https://ossci-ios.s3.amazonaws.com/executorch/\(name)-1.6.0.zip",
            checksum: binaries[name]!)
    } + [
        .target(
            name: "SwipeRuntime", dependencies: names.map { .target(name: $0) },
            // The binary includes C++ headers outside its Objective-C umbrella.
            swiftSettings: [.unsafeFlags(["-Xcc", "-Wno-incomplete-umbrella"])],
            linkerSettings: [
                .linkedLibrary("c++"), .linkedFramework("Accelerate"), .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"), .linkedFramework("CoreVideo"),
            ])
    ])
