// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ResonaCausalBoard",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ResonaCausalBoard", targets: ["ResonaCausalBoard"])
    ],
    targets: [
        .executableTarget(
            name: "ResonaCausalBoard",
            path: "Sources/ResonaCausalBoard",
            resources: [
                .process("Resources")
            ]
        )
    ]
)
