// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "kclip", platforms: [.macOS(.v13)], products: [.executable(name: "kclip", targets: ["KclipApp"])], targets: [
    .binaryTarget(name: "Sparkle", url: "https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/Sparkle-for-Swift-Package-Manager.zip", checksum: "a2117a9371eae8058cee212525e16c0613b553ab068e66e70642e3b0a3ef9628"),
    .target(name: "KclipCore"),
    .target(name: "KclipPasteProtocol"),
    .target(name: "KclipPasteSandbox"),
    .executableTarget(name: "KclipPasteService", dependencies: ["KclipPasteProtocol", "KclipPasteSandbox"]),
    .target(name: "KclipPlatform", dependencies: ["KclipCore"]),
    .executableTarget(name: "KclipApp", dependencies: ["KclipCore", "KclipPlatform", "KclipPasteProtocol", "Sparkle"], linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]),
    .executableTarget(name: "KclipSecurityTests", dependencies: ["KclipPlatform", "KclipPasteProtocol"], path: "Tests/KclipSecurityTests"),
    .executableTarget(name: "KclipDiagnostics", dependencies: ["KclipCore", "KclipPlatform", "KclipPasteProtocol"], path: "Tests/KclipDiagnostics"),
    .executableTarget(name: "KclipCoreTests", dependencies: ["KclipCore"], path: "Tests/KclipCoreTests")
])
