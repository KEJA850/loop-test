import Foundation
#if canImport(Huelle)
@testable import Huelle
#endif

/// Wo ein Drehbuch spielt: im kleinen Mac-Projekt in der Webansicht, im Test gespielt.
@MainActor
protocol Drehbuchbuehne: AnyObject {
    var zustand: Seitenlauf.Zustand { get }
    var gebauteSeiten: Int { get }
    /// Fuehrt Drehbuch.js mit diesen Angaben in der Seite aus. `nil`: keine Seite.
    func frage(_ angaben: String, _ fertig: @escaping @MainActor (String?) -> Void)
    /// `ende`, `wegwerfen`, `stumm`, `stoere`
    func tue(_ befehl: String)
}

/// Tippt der Reihe nach in der Seite, wie von Hand. Dieselben Schritte laufen am PC in Chrome (probe/drehbuch.mjs).
///
/// Dazwischen `;`:
/// - `tu`, `tu=w`: ein Tipp auf den Knopf mit `data-tu`
/// - `text:…`, `ohne:…`: warten, bis es dasteht, oder nachsehen, dass es nicht dasteht
/// - `schreibe:feld=…`
/// - `ja?`: tippt „Ja“, falls eine Frage dasteht
/// - `seite:2`: warten, bis die zweite Seite steht
/// - `steht:Titel|Text`: warten, bis dieser Bildschirm vorne ist. Hat er einen Reiter, muss auch der stimmen. Der Text darf fehlen
/// - `messen:Name|Titel|Text`: dasselbe, danach: Passt alles hin, ist alles erreichbar? Das Ergebnis steht in `messungen`
/// - `marke:1`: Steht er noch da, kommt eine Marke an den Rand. Auf dem naechsten Foto muss sie zu sehen sein
/// - `stoere:250`: ab jetzt alle 250 Millisekunden ein Minutenwechsel, dazu neuer Zucker und verspaetete Antworten (Stoerer.swift)
/// - `warte:Sekunden`, `ende`, `wegwerfen`, `stumm`
///
/// Gewartet wird nie nach Gefuehl. Ob eine Frage dasteht, sagt die Seite selbst, und die Zeit bis sie steht, zaehlt fuer sich:
/// Auf einem vollen Rechner dauerte das im Simulator schon 17 Sekunden.
@MainActor
final class Drehbuch {
    /// So lange darf ein Schritt dauern, solange die Seite steht.
    static let geduld = 30.0
    /// So lange darf es dauern, bis sie steht. Laenger als drei Versuche der Huelle.
    static let geduldMitDerSeite = 120.0

    private var schritte: [String]
    private weak var buehne: (any Drehbuchbuehne)?
    private let uhr: any Huellenuhr
    /// `laeuft 3: feld=dosis`, `fertig` oder `gescheitert: …`
    private(set) var stand = "laeuft 0"
    /// Je `messen` ein JSON aus der Seite.
    private(set) var messungen: [String] = []
    private var nummer = 0
    private var gewartet = 0.0
    private var aufDieSeiteGewartet = 0.0

    init(_ text: String, _ buehne: any Drehbuchbuehne, _ uhr: any Huellenuhr) {
        schritte = text.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        self.buehne = buehne
        self.uhr = uhr
    }

    func beginne() {
        weiter(nach: 0.2)
    }

    private func weiter(nach sekunden: Double) {
        uhr.wecke(in: sekunden) { [weak self] in
            self?.tue()
        }
    }

    private func istGetan(danach sekunden: Double = 0.05) {
        schritte.removeFirst()
        nummer += 1
        gewartet = 0
        aufDieSeiteGewartet = 0
        weiter(nach: sekunden)
    }

    private func tue() {
        guard let buehne else {
            return
        }
        guard let schritt = schritte.first else {
            stand = "fertig"
            return
        }
        stand = "laeuft \(nummer): \(schritt)"
        if let dauer = Self.angabe(schritt, "warte:").flatMap(Double.init) {
            istGetan(danach: dauer)
            return
        }
        if ["ende", "wegwerfen", "stumm"].contains(schritt) {
            buehne.tue(schritt)
            istGetan()
            return
        }
        if buehne.zustand == .notseite {
            stand = "gescheitert: \(schritt) (Notseite)"
            return
        }
        let verlangt = Self.angabe(schritt, "seite:").flatMap(Int.init)
        guard buehne.zustand == .steht, buehne.gebauteSeiten >= verlangt ?? 0 else {
            warte(auf: "keine Seite", &aufDieSeiteGewartet, Self.geduldMitDerSeite)
            return
        }
        guard verlangt == nil else {
            istGetan()
            return
        }
        buehne.frage(Self.angaben(schritt)) { [weak self] antwort in
            guard let self else {
                return
            }
            if let antwort, antwort.hasPrefix("{") {
                self.messungen.append(antwort)
                self.istGetan()
            } else if antwort == "" {
                if schritt.hasPrefix("stoere:") {
                    self.buehne?.tue("stoere")
                }
                self.istGetan()
            } else {
                self.warte(auf: antwort ?? "keine Antwort", &self.gewartet, Self.geduld)
            }
        }
    }

    private func warte(auf grund: String, _ schon: inout Double, _ geduld: Double) {
        schon += 0.1
        guard schon < geduld else {
            stand = "gescheitert: \(schritte.first ?? "") (\(grund))"
            return
        }
        weiter(nach: 0.1)
    }

    private static func angabe(_ schritt: String, _ anfang: String) -> String? {
        schritt.hasPrefix(anfang) ? String(schritt.dropFirst(anfang.count)) : nil
    }

    static func angaben(_ schritt: String) -> String {
        var felder: [String: String]
        if let text = angabe(schritt, "text:") {
            felder = ["art": "text", "w": text]
        } else if let text = angabe(schritt, "ohne:") {
            felder = ["art": "ohne", "w": text]
        } else if let zahl = angabe(schritt, "stoere:") {
            felder = ["art": "stoere", "w": zahl]
        } else if let zahl = angabe(schritt, "marke:") {
            felder = ["art": "marke", "w": zahl]
        } else if let was = angabe(schritt, "messen:") ?? angabe(schritt, "steht:").map({ "|" + $0 }) {
            let teile = was.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            felder = ["art": schritt.hasPrefix("messen:") ? "messen" : "steht", "w": teile[0]]
            felder["titel"] = teile.count > 1 ? teile[1] : nil
            felder["inhalt"] = teile.count > 2 ? teile[2] : nil
        } else if schritt == "ja?" {
            felder = ["art": "ja?"]
        } else {
            let schreibt = angabe(schritt, "schreibe:")
            let teile = (schreibt ?? schritt).split(separator: "=", maxSplits: 1).map(String.init)
            felder = ["art": schreibt == nil ? "tippe" : "schreibe", "tu": teile.first ?? ""]
            if teile.count > 1 {
                felder["w"] = teile[1]
            }
        }
        let daten = (try? JSONSerialization.data(withJSONObject: felder, options: [.sortedKeys])) ?? Data()
        return String(decoding: daten, as: UTF8.self)
    }
}
