import Foundation

/// Eine Zeile aus Loops eigener Aufzeichnung: wann es gerechnet hat und was es da wusste (DATENFORMAT.md, „Durchgang“).
///
/// Geschrieben wird sie von der Huelle, je Tag in eine Datei. Hier zaehlt nur, ob der PC sie lesen kann.
struct Durchgangszeile: Sendable {
    /// Zugleich die Kennung: Dieselbe Zeit ist derselbe Durchgang.
    let zeit: Zeitpunkt
    /// Messzeit des letzten Sensorwerts, den Loop da kannte.
    let zuckerZeit: Zeitpunkt?
    /// Wie viele Werte aus den zwei Stunden davor.
    let bekannt: Int?
    let text: String

    private static let stellen = 10

    /// Prueft wie `durchgaenge.py`. Eine einzige kaputte Zeile machte sonst die ganze Datei unlesbar.
    init?(_ zeile: String) {
        guard case .liste(let werte)? = JSONLeser.lies(Data(zeile.utf8)), werte.count == Self.stellen else {
            return nil
        }
        var rest = ArraySlice(werte)
        guard case .text(let um)? = rest.popFirst(), let zeit = Zeitpunkt(text: um) else {
            return nil
        }
        switch rest.popFirst() {
        case .null?:
            zuckerZeit = nil
        case .text(let text)?:
            guard let gelesen = Zeitpunkt(text: text) else {
                return nil
            }
            zuckerZeit = gelesen
        default:
            return nil
        }
        switch rest.popFirst() {
        case .null?, .text?:
            break
        default:
            return nil
        }
        guard rest.allSatisfy(Self.istZahlOderLeer), (rest.first == .null) == (rest.dropFirst().first == .null) else {
            return nil
        }
        self.zeit = zeit
        if case .zahl(let anzahl)? = rest.last {
            bekannt = Int(exactly: anzahl)
        } else {
            bekannt = nil
        }
        text = JSONWert.liste(werte).festerText
    }

    private static func istZahlOderLeer(_ wert: JSONWert) -> Bool {
        switch wert {
        case .null: return true
        case .zahl(let zahl): return abs(zahl) < 100_000
        default: return false
        }
    }

    /// Ab Testbeginn, nach Zeit, jeder einmal. Nach einem Absturz steht einer vielleicht doppelt da.
    static func liste(_ zeilen: [String], ab beginn: Zeitpunkt) -> [Durchgangszeile] {
        var bekannte: Set<Int> = []
        return zeilen.compactMap(Durchgangszeile.init)
            .filter { !$0.zeit.istVor(beginn) && bekannte.insert($0.zeit.tausendstel).inserted }
            .sorted { $0.zeit.istVor($1.zeit) }
    }
}

/// Zeiten, in denen Loop mehr als 16 Minuten keinen neuen Wert bekam (T25). Das PC-Programm rechnet genauso
/// (`durchgaenge.py`, `luecken`), sonst nennten Notizen und Bericht verschiedene.
enum Luecken {
    /// Fehlen nur zwei Werte, sind es mit etwas Versatz schon 15 Minuten.
    private static let ab = Dauer.minuten(16)

    static func zeilen(_ durchgaenge: [Durchgangszeile], beginn: Zeitpunkt, erstellt: Zeitpunkt) -> [String] {
        var zeilen: [String] = []
        var letzte = beginn
        var neuester: Zeitpunkt?
        for durchgang in durchgaenge {
            // Ohne neueren Wert endet keine Luecke.
            guard let zucker = durchgang.zuckerZeit, neuester.map({ zucker.istNach($0) }) ?? true else {
                continue
            }
            if letzte.dauer(bis: durchgang.zeit) > ab {
                zeilen.append("Lücke \(letzte.tagUndUhr) bis \(durchgang.zeit.uhrAm(letzte.tag))\(danach(durchgang.bekannt))")
            }
            letzte = durchgang.zeit
            neuester = zucker
        }
        if letzte.dauer(bis: erstellt) > ab {
            zeilen.append("Lücke seit \(letzte.tagUndUhr), noch offen")
        }
        return zeilen
    }

    private static func danach(_ bekannt: Int?) -> String {
        bekannt.map { ", danach kannte Loop \($0) \($0 == 1 ? "Wert" : "Werte") aus 2 Stunden" } ?? ""
    }
}

extension Zeitpunkt {
    /// „03.02.2027“
    var tagText: String {
        mitNullen(tag.tag, stellen: 2) + "." + mitNullen(tag.monat, stellen: 2) + "." + mitNullen(tag.jahr, stellen: 4)
    }

    /// „14:05“, ohne Sekunden.
    var uhrText: String {
        mitNullen(uhrzeit.stunde, stellen: 2) + ":" + mitNullen(uhrzeit.minute, stellen: 2)
    }

    /// „03.02.2027, 14:05“
    var tagUndUhr: String {
        tagText + ", " + uhrText
    }

    /// Am selben Tag nur die Uhrzeit.
    func uhrAm(_ anderer: Tag) -> String {
        tag == anderer ? uhrText : tagUndUhr
    }
}
