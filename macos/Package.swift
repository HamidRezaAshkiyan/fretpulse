// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FretPulse",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "FretPulseCore", targets: ["FretPulseCore"]),
        .executable(name: "FretPulse", targets: ["FretPulse"]),
        .executable(name: "FretPulseSelfTest", targets: ["FretPulseSelfTest"])
    ],
    targets: [
        .target(
            name: "FretPulseCore"
        ),
        .executableTarget(
            name: "FretPulse",
            dependencies: ["FretPulseCore"]
        ),
        .executableTarget(
            name: "FretPulseSelfTest",
            dependencies: ["FretPulseCore"]
        )
    ]
)
