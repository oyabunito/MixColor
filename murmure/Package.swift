// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Murmure",
    platforms: [.macOS("13.3")],
    targets: [
        // Bibliothèque officielle whisper.cpp précompilée (Apple Silicon + Intel).
        .binaryTarget(
            name: "whisper",
            url: "https://github.com/ggml-org/whisper.cpp/releases/download/v1.9.2/whisper-v1.9.2-xcframework.zip",
            checksum: "af74fed13ea7f2d5ca2a39d9f58ec177713fafd7cab63aef4e27b79f3ceca80b"
        ),
        // Logique pure, sans dépendance à l'interface : testable.
        .target(name: "MurmureCore"),
        .executableTarget(
            name: "Murmure",
            dependencies: ["MurmureCore", "whisper"],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])
            ]
        ),
        .testTarget(name: "MurmureCoreTests", dependencies: ["MurmureCore"]),
    ]
)
