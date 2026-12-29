// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "kclip", platforms: [.macOS(.v13)], products: [.executable(name: "kclip", targets: ["KclipApp"])], targets: [
    .target(name: "KclipCore"),
    .target(name: "KclipPasteProtocol"),
    .target(name: "KclipPasteSandbox"),
    .executableTarget(name: "KclipPasteService", dependencies: ["KclipPasteProtocol", "KclipPasteSandbox"]),
    .target(name: "KclipPlatform", dependencies: ["KclipCore"]),
    .executableTarget(name: "KclipApp", dependencies: ["KclipCore", "KclipPlatform", "KclipPasteProtocol"]),
    .executableTarget(name: "KclipDiagnostics", dependencies: ["KclipCore", "KclipPlatform", "KclipPasteProtocol"], path: "Tests/KclipDiagnostics"),
    .executableTarget(name: "KclipCoreTests", dependencies: ["KclipCore"], path: "Tests/KclipCoreTests")
])
