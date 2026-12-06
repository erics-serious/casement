// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Casement",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Casement",
            path: "Sources/Casement",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
