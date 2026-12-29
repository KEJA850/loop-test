// swift-tools-version: 6.0
import PackageDescription

// Nur zum Prüfen unter Linux, gegen die Attrappe. Für iOS gilt Fingerprobe.xcodeproj.
let package = Package(
    name: "Fingerprobe",
    targets: [
        .target(name: "UIKit", path: "attrappen/UIKit"),
        // Programm.swift hat den Einstieg der App, den gibt es hier nicht. pruefen.sh übersetzt es eigens.
        .target(name: "Fingerprobe", dependencies: ["UIKit"], path: "App", exclude: ["Programm.swift"]),
        .testTarget(name: "KnopfTests", dependencies: ["Fingerprobe", "UIKit"], path: "Tests/KnopfTests"),
    ],
    swiftLanguageModes: [.v5]
)
