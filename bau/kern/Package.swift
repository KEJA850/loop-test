// swift-tools-version: 6.0
import PackageDescription

// Der Kern braucht nur Foundation. Er laeuft am PC (Linux) und unveraendert in der App.
let package = Package(
    name: "Kern",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
    ],
    products: [
        .library(name: "Kern", targets: ["Kern"]),
        // Zeiten, Zeitzonen, sicheres Schreiben und Loops Durchgaenge. Die fertige App bekommt nur diesen Teil.
        .library(name: "Grundlage", targets: ["Grundlage"]),
    ],
    targets: [
        // Liegt im Ordner des Kerns. So laesst sich auch alles zusammen in einem Modul uebersetzen.
        .target(name: "Grundlage", path: "Sources/Kern/Grundlage"),
        .target(name: "Kern", dependencies: ["Grundlage"], exclude: ["Grundlage"]),
        .testTarget(name: "KernTests", dependencies: ["Kern", "Grundlage"], exclude: ["Felder", "Folgen"]),
    ]
)
