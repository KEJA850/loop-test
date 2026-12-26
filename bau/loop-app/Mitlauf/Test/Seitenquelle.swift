#if canImport(CoreGraphics)
// Auf Linux steckt CGRect in Foundation, bei Apple nur der Name davon.
import CoreGraphics
#endif
import Foundation

/// Was es unter `seite://app/…` gibt: die drei Dateien der Seite und das gewaehlte Foto. Sonst nichts.
struct Seitenquelle: Sendable {
    static let schema = "seite"
    static let rechner = "app"
    static let start = "seite://app/index.html"
    static let dateien = ["index.html": "text/html", "seite.css": "text/css", "seite.js": "text/javascript"]

    struct Datei: Equatable, Sendable {
        let inhalt: Data
        let art: String

        /// Ohne `no-store` zeigte die Webansicht nach einem Update vielleicht noch die alte Seite.
        var kopfzeilen: [String: String] {
            [
                "Content-Type": art.hasPrefix("text/") ? art + "; charset=utf-8" : art,
                "Content-Length": String(inhalt.count),
                "Cache-Control": "no-store",
            ]
        }
    }

    /// Liest eine Datei der Seite aus dem App-Paket.
    let lies: @Sendable (_ name: String) -> Data?
    let foto: @Sendable (UUID) -> Data?

    /// `nil`: gibt es nicht. Verglichen wird der ganze Pfad, darum fuehrt kein `..` hinaus.
    func datei(_ adresse: URL?) -> Datei? {
        guard let adresse, Self.istEigene(adresse) else {
            return nil
        }
        let pfad = adresse.path
        if let art = Self.dateien[String(pfad.dropFirst())] {
            return lies(String(pfad.dropFirst())).map { Datei(inhalt: $0, art: art) }
        }
        return Self.kennung(pfad).flatMap(foto).map { Datei(inhalt: $0, art: "image/jpeg") }
    }

    private static func kennung(_ pfad: String) -> UUID? {
        guard pfad.hasPrefix("/bild/"), pfad.hasSuffix(".jpg") else {
            return nil
        }
        let name = String(pfad.dropFirst("/bild/".count).dropLast(".jpg".count))
        return UUID(uuidString: name)
    }

    private static func istEigene(_ adresse: URL) -> Bool {
        adresse.scheme == schema && adresse.host == rechner && adresse.port == nil && adresse.user == nil
    }

    /// Wohin die Webansicht als Ganzes darf: nur auf ihre eine Seite. Alles andere waere ein fremder Bildschirm in der App.
    static func darfHin(_ adresse: URL?) -> Bool {
        guard let adresse, istEigene(adresse) else {
            return false
        }
        return adresse.path == "/index.html"
    }
}

/// Wie viel die Tastatur von der Ansicht verdeckt. Alles in denselben Punkten gemessen.
enum Tastatur {
    static func verdeckt(ansicht: CGRect, tastatur: CGRect) -> CGFloat {
        // Eine Tastatur ohne Hoehe ist zu. Reicht sie nicht bis unten, schwebt sie und schiebt nichts.
        guard tastatur.height > 0, tastatur.width > 0, tastatur.maxY >= ansicht.maxY - 1 else {
            return 0
        }
        return min(max(0, ansicht.maxY - tastatur.minY), max(0, ansicht.height))
    }
}
