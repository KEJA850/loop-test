// swift-tools-version: 6.0
import PackageDescription

// Der Kern braucht nur Foundation. Er laeuft am PC (Linux) und spaeter unveraendert in der App.
let package = Package(
    name: "Kern",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(name: "Kern", targets: ["Kern"]),
    ],
    targets: [
        .target(name: "Kern"),
        .testTarget(name: "KernTests", dependencies: ["Kern"], exclude: ["Felder", "Folgen"]),
    ]
)
