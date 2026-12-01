// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Veil",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "Veil", targets: ["Veil"])],
    targets: [
        .executableTarget(name: "Veil"),
        .testTarget(name: "VeilTests", dependencies: ["Veil"])
    ],
    swiftLanguageModes: [.v5]
)
