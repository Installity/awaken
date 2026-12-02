// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AwakenCore",
    platforms: [.iOS(.v17)],
    products: [.library(name: "AwakenCore", targets: ["AwakenCore"])],
    targets: [
        .target(name: "AwakenCore"),
        .testTarget(name: "AwakenCoreTests", dependencies: ["AwakenCore"]),
    ]
)
