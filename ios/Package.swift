// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "PrintCore",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [.library(name: "PrintCore", targets: ["PrintCore"])],
    targets: [.target(name: "PrintCore", path: "Core"),
              .testTarget(name: "PrintCoreTests", dependencies: ["PrintCore"], path: "Tests/PrintCoreTests")]
)
