// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "KnockKnock",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "knockd", targets: ["knockd"]),
        .executable(name: "KnockKnock", targets: ["KnockKnock"]),
    ],
    targets: [
        .target(name: "KnockCore"),
        .executableTarget(
            name: "knockd",
            dependencies: ["KnockCore"],
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .executableTarget(
            name: "KnockKnock",
            dependencies: ["KnockCore"],
            linkerSettings: [.linkedFramework("ServiceManagement")]
        ),
        .testTarget(name: "KnockCoreTests", dependencies: ["KnockCore"]),
        .testTarget(name: "KnockKnockTests", dependencies: ["KnockKnock", "KnockCore"]),
    ],
    swiftLanguageModes: [.v5]
)
