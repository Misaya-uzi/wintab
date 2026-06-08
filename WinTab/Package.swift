// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "WinTab",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "WinTab", targets: ["WinTab"])
    ],
    targets: [
        .executableTarget(
            name: "WinTab",
            linkerSettings: [
                .linkedFramework("ApplicationServices"),
                .linkedFramework("AppKit")
            ]
        )
    ]
)
