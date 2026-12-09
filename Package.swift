// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "CodexQuota",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "CodexQuotaCore", targets: ["CodexQuotaCore"]),
        .library(name: "CodexQuotaRuntime", targets: ["CodexQuotaRuntime"]),
        .executable(name: "CodexQuotaCoreCheck", targets: ["CodexQuotaCoreCheck"]),
        .executable(name: "CodexQuotaProbe", targets: ["CodexQuotaProbe"]),
        .executable(name: "CodexQuotaApp", targets: ["CodexQuotaApp"]),
        .executable(name: "CodexQuotaLauncher", targets: ["CodexQuotaLauncher"]),
    ],
    targets: [
        .target(name: "CodexQuotaCore"),
        .target(
            name: "CodexQuotaRuntime",
            dependencies: ["CodexQuotaCore"]
        ),
        .executableTarget(
            name: "CodexQuotaCoreCheck",
            dependencies: ["CodexQuotaCore", "CodexQuotaRuntime"]
        ),
        .executableTarget(
            name: "CodexQuotaProbe",
            dependencies: ["CodexQuotaCore", "CodexQuotaRuntime"]
        ),
        .executableTarget(
            name: "CodexQuotaApp",
            dependencies: ["CodexQuotaCore", "CodexQuotaRuntime"],
            path: "App/CodexQuotaApp",
            swiftSettings: [
                .define("CODEX_QUOTA_STANDALONE_DEV"),
            ]
        ),
        .executableTarget(
            name: "CodexQuotaLauncher",
            dependencies: ["CodexQuotaCore"],
            path: "App/CodexQuotaLauncher"
        ),
        .testTarget(
            name: "CodexQuotaCoreTests",
            dependencies: ["CodexQuotaCore", "CodexQuotaRuntime", "CodexQuotaApp"],
            swiftSettings: [
                .unsafeFlags([
                    "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                ]),
            ],
            linkerSettings: [
                .linkedFramework("Testing"),
                .unsafeFlags([
                    "-F", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/Frameworks",
                    "-Xlinker", "-rpath",
                    "-Xlinker", "/Library/Developer/CommandLineTools/Library/Developer/usr/lib",
                ]),
            ]
        ),
    ]
)
