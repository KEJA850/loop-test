import Foundation

/// Ihre Notizen und darunter alles, was Kevin zur Technik wissen muss. Reiner Text, ohne Programm lesbar (T26).
enum Notizendatei {
    static func schreibe(_ fest: Festgehalten, _ angaben: Dateiangaben, _ durchgaenge: [Durchgangszeile], beginn: Zeitpunkt, erstellt: Zeitpunkt) -> Data {
        // Eine Art ohne Text steht nur in der Datendatei.
        let alle = fest.protokoll.notizen.filter { $0.geloescht == nil && !$0.text.isEmpty }
        let gesendet = Set(alle.filter { fest.sendestand.stand(derNotiz: $0.id, gesendet: fest.zuletzt) == .ja }.map(\.id))
        var teile = [[
            "Notizen zur \(angaben.app.fassung)",
            // An dieser zweiten Zeile erkennt der PC die neueste Datei.
            "Erstellt: \(erstellt.tagUndUhr) Uhr",
            "Anzahl: \(alle.count)",
        ].joined(separator: "\n")]
        for (kopf, notizen) in [
            ("NEU SEIT DEM LETZTEN SENDEN", alle.filter { !gesendet.contains($0.id) }), ("SCHON GESENDET", alle.filter { gesendet.contains($0.id) }),
        ] where !notizen.isEmpty {
            teile.append(kopf)
            teile += neuesteZuerst(notizen).map { absatz($0, fest.protokoll) }
        }
        if alle.isEmpty {
            teile.append("Keine Notizen.")
        }
        teile.append("TECHNIK")
        let technik = angaben.startprotokoll.filter { !$0.isEmpty }
            + Luecken.zeilen(durchgaenge, beginn: beginn, erstellt: erstellt)
            + unlesbar(angaben.durchgaenge)
            + fest.protokoll.eintraege.compactMap(ohneZahl)
        teile.append((technik.isEmpty ? ["Nichts aufgezeichnet."] : technik).joined(separator: "\n"))
        return Data((teile.joined(separator: "\n\n") + "\n").utf8)
    }

    /// Endete die App mitten im Schreiben, ist es eine. Sind es viele, stimmt etwas nicht, und nachholen laesst es sich nicht.
    private static func unlesbar(_ zeilen: [String]) -> [String] {
        let anzahl = zeilen.filter { !$0.isEmpty && Durchgangszeile($0) == nil }.count
        return anzahl == 0 ? [] : ["Zeilen von Loops Durchgängen, die nicht lesbar sind: \(anzahl)"]
    }

    private static func neuesteZuerst(_ notizen: [Notiz]) -> [Notiz] {
        notizen.enumerated()
            .sorted { ($0.element.zeit.tausendstel, $0.offset) > ($1.element.zeit.tausendstel, $1.offset) }
            .map(\.element)
    }

    private static func absatz(_ notiz: Notiz, _ p: Protokoll) -> String {
        let art = p.umstaende.first { $0.id == notiz.umstand }.map { ", Art: " + name($0.art) } ?? ""
        return "\(notiz.zeit.tagUndUhr) Uhr, Seite „\(notiz.seite)“, Zucker: \(notiz.zucker)\(art)\n\(notiz.text)"
    }

    /// Dieselben Woerter wie auf dem Bildschirm (`ARTEN` in `regeln.js`).
    private static func name(_ art: Umstandsart) -> String {
        switch art {
        case .sport: return "Sport"
        case .krank: return "Krank"
        case .auswaerts: return "Auswärts gegessen"
        case .periode: return "Periode"
        case .stress: return "Stress"
        case .alkohol: return "Alkohol"
        case .schwer: return "Hilfe gebraucht"
        case .pod: return "Pod gewechselt"
        case .eigene: return "Eigene"
        }
    }

    /// Loop konnte nicht rechnen: Anders erfaehrt Kevin die Fehlerart nie. Auch wenn sie den Eintrag danach geaendert hat.
    private static func ohneZahl(_ eintrag: Eintrag) -> String? {
        let staende = [eintrag.jetzt] + eintrag.frueher.map(\.stand)
        guard let stand = staende.first(where: { $0.ohneVergleich == .unklar && $0.vergleich != .rechnet }) else {
            return nil
        }
        return "\(eintrag.jetzt.zeit.tagUndUhr) Uhr, Eintrag \(eintrag.jetzt.id.uuidString): Loop konnte nicht rechnen (\(stand.loopFehler ?? "ohne Angabe"))"
    }
}
