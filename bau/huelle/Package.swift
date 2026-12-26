// swift-tools-version: 6.0
import Foundation
import PackageDescription

// Nur zum Pruefen am PC und am Mac: alles aus der Huelle, was mit Foundation auskommt. Die App baut dieselben Dateien.
// PRUEFBAU=1 davor baut mit den absichtlichen Fehlern, sonst fehlen sie wie in der Fassung `test`.
let umgebung = ProcessInfo.processInfo.environment
let schalter: [SwiftSetting] = [.swiftLanguageMode(.v5), .define("TESTFASSUNG")] + (umgebung["PRUEFBAU"] == "1" ? [.define("PRUEFBAU")] : [])
let kern = umgebung["KERN"] ?? "../kern"

let package = Package(
    name: "Huelle",
    platforms: [.iOS(.v17), .macOS(.v14)],
    dependencies: [.package(name: "Kern", path: kern)],
    targets: [
        .target(
            name: "Huelle", dependencies: ["Kern"], path: "Mitlauf/Test",
            // Diese brauchen UIKit oder WebKit. attrappen/pruefen.sh uebersetzt sie gegen Attrappen.
            exclude: ["Webansicht.swift", "Notseite.swift", "Geraet.swift", "Pruefbau.swift", "Bildrechner.swift"],
            swiftSettings: schalter
        ),
        // Loop, Sensor und Dateien gespielt, wie im kleinen Mac-Projekt.
        .target(name: "Gespielt", dependencies: ["Huelle", "Kern"], path: "d2/Gespielt", swiftSettings: schalter),
        // Die echte Huelle mit dem echten Kern hinter einer Seite in Chrome, siehe probe/LIESMICH.md.
        .executableTarget(name: "huellenprobe", dependencies: ["Huelle", "Gespielt", "Kern"], path: "probe/Sources", swiftSettings: schalter),
        // Das Lesen der Marke auf den Fotos aus dem Simulator.
        .target(name: "Marke", path: "d2/UITests", exclude: ["Bildrand.swift", "D2Tests.swift", "Fingerspiel.h", "Fingerspiel.m", "SchriftTests.swift", "Simulatorfall.swift"], sources: ["Marke.swift"], swiftSettings: schalter),
        .testTarget(name: "HuelleTests", dependencies: ["Huelle", "Gespielt", "Kern", "Marke"], path: "Tests/HuelleTests", swiftSettings: schalter),
    ]
)
