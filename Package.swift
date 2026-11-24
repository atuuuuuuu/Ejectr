// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Ejectr",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Ejectr", path: "Sources/Ejectr"),
        .testTarget(name: "EjectrTests", dependencies: ["Ejectr"], path: "Tests/EjectrTests"),
    ]
)
