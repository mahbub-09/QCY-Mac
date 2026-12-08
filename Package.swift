// swift-tools-version: 5.9
import Foundation
import PackageDescription

let infoPlist = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().appendingPathComponent("Config/Info.plist").path

let package = Package(
    name: "QCYMac",
    platforms: [.macOS(.v13)],
    products: [.library(name: "QCYKit", targets: ["QCYKit"]), .executable(name: "qcy-discovery", targets: ["QCYDiscovery"])],
    targets: [
        .executableTarget(name: "QCYDiscovery", dependencies: ["RCSP", "QCYKit"], linkerSettings: [
            .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT",
                          "-Xlinker", "__info_plist", "-Xlinker", infoPlist])
        ]),
        .target(name: "RCSP"),
        .target(name: "QCYKit", dependencies: ["RCSP"]),
        .testTarget(name: "QCYKitTests", dependencies: ["QCYKit", "RCSP"]),
        .testTarget(name: "RCSPTests", dependencies: ["RCSP"])
    ]
)
