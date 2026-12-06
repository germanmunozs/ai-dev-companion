// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "NEOKit",
  platforms: [.macOS(.v14)],
  products: [
    .library(name: "NEOCore", targets: ["NEOCore"]),
    .library(name: "AIDevClient", targets: ["AIDevClient"]),
  ],
  targets: [
    .target(name: "NEOCore"),
    .target(name: "AIDevClient", dependencies: ["NEOCore"]),
    .testTarget(name: "NEOCoreTests", dependencies: ["NEOCore"]),
    .testTarget(name: "AIDevClientTests", dependencies: ["AIDevClient", "NEOCore"]),
  ],
  swiftLanguageModes: [.v6]
)
