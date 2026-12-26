// swift-tools-version: 6.0
import PackageDescription

// Nur für Prüfung 8 der Vorprüfung, kommt nie in eine App. vorpruefung.sh legt eine Kopie neben bau/kern
// und dazu die Dateien aus Mitlauf/Gemeinsam/Anzeige, die ohne Apples Bausteine auskommen.
let package = Package(
    name: "Vergleich",
    dependencies: [.package(path: "../bau/kern")],
    targets: [.executableTarget(name: "Vergleich", dependencies: [.product(name: "Kern", package: "kern")])]
)
