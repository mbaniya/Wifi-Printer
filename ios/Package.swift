// swift-tools-version: 5.9
import PackageDescription
#if os(Linux)
let excluded = ["IPPClient.swift"] // TLS and the production transport require Apple Security.
#else
let excluded: [String] = []
#endif
let package = Package(
    name: "PrintCore",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "PrintCore", targets: ["PrintCore"])],
    targets: [.target(name: "PrintCore", path: "Core", exclude: excluded),
              .testTarget(name: "PrintCoreTests", dependencies: ["PrintCore"], path: "Tests/PrintCoreTests")]
)
