import Foundation

/// Der ganze Test als JSON fuer das PC-Programm, Format 1. Die einzige Feldliste ist `loop-auswertung/DATENFORMAT.md`.
///
/// Zeiten werden nur abgeschrieben, nie umgerechnet. Was nur die App braucht, steht nicht darin (bruecke.md 2.6).
enum Datendatei {
    static func schreibe(_ fest: Festgehalten, _ angaben: Dateiangaben, _ durchgaenge: [Durchgangszeile], beginn: Zeitpunkt, erstellt: Zeitpunkt) -> Data {
        let p = fest.protokoll
        let inhalt = fest.sendestand.inhalt
        let felder: [(String, String)] = [
            ("format", "1"),
            ("app", app(angaben.app)),
            ("einheit", JSONWert.text("mg/dL").festerText),
            ("erstellt", JSONWert.text(erstellt.text).festerText),
            ("test_beginn", JSONWert.text(beginn.text).festerText),
            ("zucker", liste(zucker(p, angaben.sensorwerte, ab: beginn))),
            ("eintraege", liste(inhalt["eintraege"])),
            ("pumpe", liste(p.pumpe.map { JSONWert(p.mitWirklichemEnde($0)).festerText })),
            ("werte", liste(inhalt["werte"])),
            ("insulin", liste(inhalt["insulin"])),
            ("pumpenuhr", liste(inhalt["pumpenuhr"])),
            ("durchgaenge", liste(durchgaenge.map(\.text))),
            ("umstaende", liste(inhalt["umstaende"])),
            ("tage", liste(inhalt["tage"])),
        ]
        let zeilen = felder.map { JSONWert.text($0.0).festerText + ":" + $0.1 }
        return Data(("{" + zeilen.joined(separator: ",\n") + "}\n").utf8)
    }

    private static func app(_ app: Dateiangaben.App) -> String {
        JSONWert.felder([
            "fassung": .text(app.fassung), "loop_version": .text(app.loopVersion), "bau": .text(app.bau), "iphone": .text(app.iphone), "ios": .text(app.ios),
        ]).festerText
    }

    /// Jede Zeile fuer sich, dann laesst sich die Datei auch mit dem Auge lesen.
    private static func liste(_ zeilen: [String]) -> String {
        zeilen.isEmpty ? "[]" : "[\n" + zeilen.joined(separator: ",\n") + "]"
    }

    private static func liste(_ wert: JSONWert?) -> String {
        guard case .liste(let zeilen)? = wert else {
            return "[]"
        }
        return liste(zeilen.map(\.festerText))
    }

    // MARK: Zucker

    /// Sensorwerte und Fingertests nach Zeit. Ein geloeschter Fingertest faellt weg.
    private static func zucker(_ p: Protokoll, _ sensorwerte: [Sensorwert], ab beginn: Zeitpunkt) -> [String] {
        let zonen = Messzonen(p.zeitzonen)
        var zeilen = sensorwerte.compactMap { wert -> (zeit: Zeitpunkt, text: String)? in
            guard let zeit = zonen.zeitpunkt(wert.zeit), !zeit.istVor(beginn) else {
                return nil
            }
            return (zeit, zeile(zeit, wert.art))
        }
        zeilen += p.fingertests.filter { $0.geloescht == nil }.map { ($0.zeit, zeile($0.zeit, $0.wert, "f")) }
        return zeilen.enumerated()
            .sorted { ($0.element.zeit.tausendstel, $0.offset) < ($1.element.zeit.tausendstel, $1.offset) }
            .map(\.element.text)
    }

    private static func zeile(_ zeit: Zeitpunkt, _ art: Sensorwert.Art) -> String {
        switch art {
        case .zahl(let wert): return zeile(zeit, wert, "s")
        case .kalibriert(let wert): return zeile(zeit, wert, "k")
        // Ausserhalb des Messbereichs hat der Sensor keine Zahl gemessen. Diese zwei stehen fuer die Grenzen.
        case .tief: return zeile(zeit, 40, "tief")
        case .hoch: return zeile(zeit, 400, "hoch")
        }
    }

    private static func zeile(_ zeit: Zeitpunkt, _ wert: Int, _ art: String) -> String {
        "[\"\(zeit.text)\",\(wert),\"\(art)\"]"
    }
}

/// Welcher Abstand beim Messen galt. Loops Werte kennen nur den Moment. Fuer Zehntausende Werte, darum jede Zone nur einmal.
private struct Messzonen {
    private let staende: [(ab: Date, zone: TimeZone)]

    init(_ liste: Zeitzonenliste) {
        staende = liste.staende.compactMap { stand in
            liste.zone(zu: stand.ab.datum).map { (stand.ab.datum, $0) }
        }
    }

    func zeitpunkt(_ datum: Date) -> Zeitpunkt? {
        let stand = staende.last { $0.ab <= datum } ?? staende.first
        return stand.flatMap { Zeitpunkt(datum: datum, zone: $0.zone) }
    }
}

extension Protokoll {
    /// In der Datei steht das wirkliche Ende. Loest eine neue Umstellung sie ab, wurde es mit der neuen eingetragen,
    /// ausser sie hatte es schon selbst eingetragen (T10, T14).
    func mitWirklichemEnde(_ umstellung: Pumpenaenderung) -> Pumpenaenderung {
        guard let neue = abgeloest(umstellung) else {
            return umstellung
        }
        var neu = umstellung
        neu.ende = neue.beginn
        neu.endeEingabe = umstellung.endeEingabe ?? neue.eingabe
        return neu
    }
}
