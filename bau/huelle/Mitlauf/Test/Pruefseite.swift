#if PRUEFBAU
import Foundation
import Kern

/// Erfundener Zucker. Im kleinen Mac-Projekt ganz gespielt, in Loop der MockCGMManager (T21a).
@MainActor
protocol Pruefsensor: AnyObject {
    /// Ein neuer Wert, eben gemessen. Pfeil wie auf „Heute“, `nil`: keiner.
    func gib(_ art: Messwert.Art, pfeil: String?)
    /// Jede Minute von selbst ein neuer Wert.
    var laeuftVonSelbst: Bool { get set }
}

/// Eine Zeile auf der Seite „Pruefbau“. Loops eigene Schalter (T21a) kommen genauso dazu.
struct Pruefzeile {
    let titel: String
    /// Was gerade gilt, steht rechts.
    var stand: @MainActor () -> String = { "" }
    let tu: @MainActor () -> Void
    /// Danach geht die Seite zu, damit zu sehen ist, was passiert.
    var schliesst = false
}

/// Was auf der Seite „Pruefbau“ steht. Gezeichnet wird sie in Pruefbau.swift.
/// Welche Punkte die Schalter brauchen, steht in bau/am-iphone-pruefen.md.
@MainActor
final class Pruefseite {
    struct Abschnitt {
        let titel: String
        let zeilen: [Pruefzeile]
    }

    private let huelle: Apphuelle
    private let schalter: Pruefschalter
    private let sensor: (any Pruefsensor)?
    private let weitere: [Pruefzeile]
    private let zettel: any Merkzettel
    private var pfeil = 3

    static let pfeile = ["⇈", "↑", "↗", "→", "↘", "↓", "⇊", nil]
    /// Vor dem naechsten App-Start so viele erfundene Tage anlegen.
    static let tageBeimStart = "tage_beim_start"
    /// 1: unlesbar, 2: aus einer anderen Version.
    static let eingabeBeimStart = "eingabe_beim_start"
    /// 1: nur der neueste Stand unlesbar, 2: alle vier.
    static let protokollBeimStart = "protokoll_beim_start"

    init(_ huelle: Apphuelle, sensor: (any Pruefsensor)?, zeilen: [Pruefzeile] = [], zettel: any Merkzettel = Merkzettelblock()) {
        self.huelle = huelle
        self.sensor = sensor
        self.zettel = zettel
        schalter = huelle.pruefschalter
        weitere = zeilen
    }

    var abschnitte: [Abschnitt] {
        [messungen, seite, speichern, zucker, anfang].compactMap { $0 }
            + (weitere.isEmpty ? [] : [Abschnitt(titel: "Loop", zeilen: weitere)])
    }

    /// Der Reihe nach weiter, am Ende wieder von vorn.
    private static func weiter<Wert: Equatable>(_ jetzt: Wert, _ werte: [Wert]) -> Wert {
        guard let stelle = werte.firstIndex(of: jetzt), stelle + 1 < werte.count else {
            return werte[0]
        }
        return werte[stelle + 1]
    }

    private static func mal(_ anzahl: Int) -> String {
        anzahl == 0 ? "aus" : "noch \(anzahl)-mal"
    }

    // MARK: Drei Zahlen (Punkt 30)

    private var messungen: Abschnitt {
        func sekunden(_ wert: Double?) -> String {
            wert.map { String(format: "%.2f s", $0).replacingOccurrences(of: ".", with: ",") } ?? "–"
        }
        let lauf = huelle.lauf
        return Abschnitt(
            titel: "Gemessen",
            zeilen: [
                Pruefzeile(
                    titel: "Start bis zum ersten Bild", stand: { "\(sekunden(lauf.messung.bisBild)), Seite nach \(sekunden(lauf.messung.bisLaden))" }, tu: {}),
                Pruefzeile(titel: "Ein Bild", stand: { "\(sekunden(lauf.messung.letztesBild)), längstes \(sekunden(lauf.messung.laengstesBild))" }, tu: {}),
                Pruefzeile(titel: "Eine Nachricht", stand: { "\((lauf.messung.letzterStand + 500) / 1000) kB" }, tu: {}),
            ] + einzeln)
    }

    /// Was iOS braucht und was wir. Dieselben Zahlen stehen im Startprotokoll.
    private var einzeln: [Pruefzeile] {
        let messung = huelle.lauf.messung
        return messung.start.dauern(beginn: messung.gebauteSeiten == 1 ? huelle.prozessbeginn : nil).map { schritt, sekunden in
            Pruefzeile(titel: "… davon " + schritt.name, stand: { Startzeiten.text(sekunden) + " s" }, tu: {})
        }
    }

    // MARK: Punkte 5, 10, 11, 12

    private var seite: Abschnitt {
        let schalter = schalter
        let lauf = huelle.lauf
        return Abschnitt(
            titel: "Seite",
            zeilen: [
                Pruefzeile(
                    titel: "Antwort verzögern",
                    stand: { schalter.verzoegerung == 0 ? "aus" : "\(Int(schalter.verzoegerung)) Sekunden" },
                    tu: { schalter.verzoegerung = Self.weiter(schalter.verzoegerung, [0, 3, 20]) }),
                Pruefzeile(titel: "Seite jetzt wegwerfen", tu: { lauf.wirfSeiteWeg() }, schliesst: true),
                Pruefzeile(
                    titel: "Seite antwortet nach der Rückkehr nicht", stand: { schalter.stummNachRueckkehr ? "ein" : "aus" },
                    tu: { schalter.stummNachRueckkehr.toggle() }),
                Pruefzeile(
                    titel: "Zeichnen scheitert", stand: { Self.mal(schalter.zeichnenScheitert) },
                    tu: { schalter.zeichnenScheitert = Self.weiter(schalter.zeichnenScheitert, [0, 1, 3]) }),
                Pruefzeile(
                    titel: "Antwort verschlucken", stand: { Self.mal(schalter.verschluckeAntworten) },
                    tu: { schalter.verschluckeAntworten = Self.weiter(schalter.verschluckeAntworten, [0, 1]) }),
                Pruefzeile(
                    titel: "Kern sagt „veraltet“", stand: { Self.mal(schalter.veraltet) },
                    tu: { schalter.veraltet = Self.weiter(schalter.veraltet, [0, 1, 3]) }),
                Pruefzeile(
                    titel: "Wächter im Kern greift", stand: { Self.mal(schalter.waechterGreift) },
                    tu: { schalter.waechterGreift = Self.weiter(schalter.waechterGreift, [0, 1]) }),
                Pruefzeile(
                    titel: "Datendatei lässt sich nicht erstellen", stand: { Self.mal(schalter.dateiScheitert) },
                    tu: { schalter.dateiScheitert = Self.weiter(schalter.dateiScheitert, [0, 1]) }),
                Pruefzeile(
                    titel: "Sensorsuche endet im Hintergrund", stand: { schalter.sucheEndetHinten ? "ein" : "aus" },
                    tu: { schalter.sucheEndetHinten.toggle() }),
            ])
    }

    // MARK: Punkt 6

    private var speichern: Abschnitt {
        let platte = schalter.platte
        return Abschnitt(
            titel: "Speichern",
            zeilen: [
                Pruefzeile(
                    titel: "Speichern scheitert", stand: { Self.mal(platte.scheitertNoch) },
                    tu: { platte.scheitertNoch = platte.scheitertNoch >= 5 ? 0 : platte.scheitertNoch + 1 }),
                Pruefzeile(
                    titel: "App beim nächsten Speichern beenden", stand: { platte.naechstesEnde.name },
                    tu: { platte.beendeBei(Self.weiter(platte.naechstesEnde, Plattenschalter.Ende.allCases)) }),
            ])
    }

    // MARK: Punkte 22 und 29

    private var zucker: Abschnitt? {
        guard let sensor else {
            return nil
        }
        func gib(_ wert: Int) -> Pruefzeile {
            Pruefzeile(titel: "Zucker \(wert)", tu: { [weak self] in sensor.gib(.zahl(wert), pfeil: self?.gewaehlterPfeil) })
        }
        return Abschnitt(
            titel: "Gespielter Zucker",
            zeilen: [
                Pruefzeile(
                    titel: "Pfeil", stand: { [weak self] in self?.gewaehlterPfeil ?? "keiner" },
                    tu: { [weak self] in
                        guard let self else {
                            return
                        }
                        self.pfeil = (self.pfeil + 1) % Self.pfeile.count
                    }),
                gib(122), gib(69), gib(70), gib(180), gib(181),
                Pruefzeile(titel: "TIEF", tu: { sensor.gib(.tief, pfeil: nil) }),
                Pruefzeile(titel: "HOCH", tu: { sensor.gib(.hoch, pfeil: nil) }),
                Pruefzeile(
                    titel: "Jede Minute ein neuer Wert", stand: { sensor.laeuftVonSelbst ? "ein" : "aus" },
                    tu: { sensor.laeuftVonSelbst.toggle() }),
            ])
    }

    private var gewaehlterPfeil: String? {
        Self.pfeile[pfeil]
    }

    // MARK: Punkt 30, beim naechsten App-Start

    private var anfang: Abschnitt {
        let zettel = zettel
        func wahl(_ titel: String, _ name: String, _ woerter: [String]) -> Pruefzeile {
            Pruefzeile(
                titel: titel, stand: { woerter[min(max(0, zettel.zahl(name)), woerter.count - 1)] },
                tu: { zettel.setze((zettel.zahl(name) + 1) % woerter.count, name) })
        }
        return Abschnitt(
            titel: "Beim nächsten App-Start",
            zeilen: [
                wahl("Angefangene Eingabe", Self.eingabeBeimStart, ["wie sie ist", "unlesbar", "aus einer anderen Version"]),
                wahl("Protokoll", Self.protokollBeimStart, ["wie es ist", "neuester Stand unlesbar", "alle vier unlesbar"]),
                Pruefzeile(
                    titel: "Erfundene Einträge", stand: { zettel.zahl(Self.tageBeimStart) == 0 ? "aus" : "\(zettel.zahl(Self.tageBeimStart)) Tage" },
                    tu: { zettel.setze(Self.weiter(zettel.zahl(Self.tageBeimStart), [0, 4, 90]), Self.tageBeimStart) })
            ])
    }

    /// Direkt vor dem Anlegen des Kerns rufen. Wirkt einmal.
    static func bereiteVor(_ platte: any Platte, zettel: any Merkzettel = Merkzettelblock(), jetzt: Date = Date(), zone: TimeZone = .current) {
        func nimm(_ name: String) -> Int {
            let zahl = zettel.zahl(name)
            zettel.setze(0, name)
            return zahl
        }
        let tage = nimm(tageBeimStart)
        if tage > 0, let protokoll = Erfundenes.protokoll(tage: tage, jetzt: jetzt, zone: zone) {
            _ = Erfundenes.lege(protokoll, in: platte)
        }
        switch nimm(eingabeBeimStart) {
        case 1: Kaputtes.mache("sicherung", in: platte)
        case 2: Kaputtes.gibAndereVersion(in: platte)
        default: break
        }
        switch nimm(protokollBeimStart) {
        case 1: Kaputtes.mache("protokoll", in: platte)
        case 2: ["protokoll", "protokoll-1", "protokoll-2", "protokoll-3"].forEach { Kaputtes.mache($0, in: platte) }
        default: break
        }
    }
}

/// Macht Dateien des Kerns kaputt, bevor er sie zum ersten Mal liest. Nur im Pruefbau, dort ist alles erfunden.
enum Kaputtes {
    /// Ueberschreibt die ersten 100 Byte (T21a). Fehlt die Datei, passiert nichts.
    static func mache(_ stamm: String, in platte: any Platte) {
        guard case .inhalt(let daten) = platte.lies(stamm + ".json") else {
            return
        }
        lege(Data(repeating: UInt8(ascii: "x"), count: 100) + daten.dropFirst(100), stamm, platte)
    }

    /// Die angefangene Eingabe sieht aus, als kaeme sie aus einer spaeteren App. Ist nichts offen, bleibt sie, wie sie ist.
    static func gibAndereVersion(in platte: any Platte) {
        guard case .inhalt(let daten) = platte.lies("sicherung.json"),
              var felder = (try? JSONSerialization.jsonObject(with: daten)) as? [String: Any],
              var inhalt = felder["inhalt"] as? [String: Any] else {
            return
        }
        inhalt["version"] = 2
        felder["inhalt"] = inhalt
        if let neu = try? JSONSerialization.data(withJSONObject: felder) {
            lege(neu, "sicherung", platte)
        }
    }

    private static func lege(_ daten: Data, _ stamm: String, _ platte: any Platte) {
        try? platte.schreibe(daten, in: stamm + ".neu")
        try? platte.ersetze(stamm + ".json", durch: stamm + ".neu")
    }
}
#endif
