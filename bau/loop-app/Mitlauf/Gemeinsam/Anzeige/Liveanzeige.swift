import Foundation

/// Was auf dem Sperrbildschirm und neben der Kamera steht (Bauplan T24). Reines Rechnen, gezeichnet wird in `Mitlauf/Widget`.
///
/// Die Anzeige laeuft ausserhalb der App. iOS zeichnet sie nur neu, wenn die App etwas schickt oder die Ablaufzeit
/// erreicht ist. Darum steht hier nie „vor 5 Min.“, sondern immer die Uhrzeit des Werts.
struct Liveanzeige: Equatable, Sendable {
    /// Der letzte Messwert ueberhaupt, egal wie alt.
    struct Messung: Equatable, Sendable {
        enum Art: Equatable, Sendable {
            case zahl(Int)
            case tief
            case hoch
        }

        var art: Art
        var zeit: Date
        /// Aus demselben Messwert wie die Zahl. Der Sensor darf ihn weglassen.
        var pfeil: Zuckerpfeil?
    }

    struct Lage: Equatable, Sendable {
        /// `nil`: Es gab noch nie einen.
        var messung: Messung?
        var bluetoothAus = false
        /// Wann der neue Sensor seinen ersten Wert liefert.
        var waermtAufBis: Date?
        /// Wann die Suche aufgibt.
        var sucheBis: Date?
        /// iOS sagt, die Ablaufzeit ist vorbei.
        var istAbgelaufen = false
    }

    /// „127“, „TIEF“, „HOCH“ oder „– –“
    var gross: String
    var pfeil = ""
    /// „mg/dL, sinkt“. Leer, wenn keine Zahl dasteht.
    var daneben = ""
    /// „um 12:18“ oder warum nichts dasteht.
    var zeile: String
    /// Die Uhrzeit fuer die kleine Anzeige neben der Kamera. Leer bei „– –“.
    var kurz = ""
    var mitRat = false
    var mitKurve = false
    /// Steht eine frische Messung da? Danach richtet sich nur die Farbe.
    var istFrisch = false

    static let rat = "Schau in die Dexcom-App."

    init(_ lage: Lage, jetzt: Date, zone: TimeZone = .current) {
        gross = Zuckeranzeige.ohneWert
        if !lage.istAbgelaufen, let bis = lage.waermtAufBis, jetzt < bis.addingTimeInterval(Livezeiten.nachDemAufwaermen) {
            zeile = "Neuer Sensor wärmt auf, erster Wert gegen " + Self.uhrzeit(bis, zone)
            return
        }
        if !lage.istAbgelaufen, let bis = lage.sucheBis, jetzt < bis {
            zeile = "Sensor wird gesucht"
            return
        }
        guard let messung = lage.messung else {
            zeile = "Noch kein Sensor verbunden"
            return
        }
        let wann = Self.wann(messung.zeit, jetzt: jetzt, zone: zone)
        guard !lage.istAbgelaufen, Zuckeranzeige.zeigtZahl(gemessen: messung.zeit, jetzt: jetzt) else {
            zeile = "Letzter Wert \(Self.kurz(messung.art))"
            // Aus der Zukunft: Die Uhr stimmt nicht, also auch diese Uhrzeit nicht.
            if jetzt.timeIntervalSince(messung.zeit) >= -60 {
                zeile += " " + wann
            }
            mitRat = !lage.bluetoothAus
            return
        }
        istFrisch = true
        mitKurve = true
        gross = Self.kurz(messung.art)
        kurz = Self.uhrzeit(messung.zeit, zone)
        switch messung.art {
        case .zahl(let zahl):
            pfeil = messung.pfeil?.zeichen ?? ""
            let wort = [Zuckeranzeige.wort(mgdl: zahl), messung.pfeil?.wort ?? ""].filter { !$0.isEmpty }
            daneben = ([Zuckeranzeige.einheit] + wort).joined(separator: ", ")
            zeile = wann
        case .tief:
            zeile = "Unter dem Messbereich, " + wann
            mitRat = !lage.bluetoothAus
        case .hoch:
            zeile = "Über dem Messbereich, " + wann
            mitRat = !lage.bluetoothAus
        }
    }

    /// Fuers Vorlesen: ganze Woerter statt Zeichen.
    var vorlesen: String {
        let was: String
        switch gross {
        case Zuckeranzeige.ohneWert: was = "unbekannt"
        case "TIEF", "HOCH": was = gross.lowercased()
        default: was = ([gross] + (daneben.isEmpty ? [] : [String(daneben.dropFirst(Zuckeranzeige.einheit.count + 2))]))
            .filter { !$0.isEmpty }.joined(separator: ", ")
        }
        return "Zucker \(was). \(zeile)." + (mitRat ? " " + Self.rat : "")
    }

    /// Nie 40 oder 400: Das hat der Sensor nie gemessen, Loop speichert es nur so.
    private static func kurz(_ art: Messung.Art) -> String {
        switch art {
        case .zahl(let zahl): return String(zahl)
        case .tief: return "TIEF"
        case .hoch: return "HOCH"
        }
    }

    /// „um 12:18“, „gestern um 23:50“ oder „am 24.12. um 23:50“.
    static func wann(_ zeit: Date, jetzt: Date, zone: TimeZone) -> String {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        let um = "um " + uhrzeit(zeit, zone)
        let tage = kalender.dateComponents([.day], from: kalender.startOfDay(for: zeit), to: kalender.startOfDay(for: jetzt)).day ?? 0
        switch tage {
        case ...0:
            return um
        case 1:
            return "gestern " + um
        default:
            let teile = kalender.dateComponents([.day, .month], from: zeit)
            return "am \(teile.day ?? 0).\(teile.month ?? 0). " + um
        }
    }

    /// Immer mit 24 Stunden, egal was am iPhone eingestellt ist.
    static func uhrzeit(_ zeit: Date, _ zone: TimeZone) -> String {
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        let teile = kalender.dateComponents([.hour, .minute], from: zeit)
        return String(format: "%02d:%02d", teile.hour ?? 0, teile.minute ?? 0)
    }
}

/// Die kleine Kurve, schon in Punkte umgerechnet. Y waechst nach unten, wie beim Zeichnen.
enum Livekurve {
    struct Punkt: Equatable, Sendable {
        var x: Double
        var y: Double
    }

    static let dauer: TimeInterval = 90 * 60
    /// Fehlt laenger ein Wert, ist dort keine Linie (Vertrag 4.1).
    static let luecke: TimeInterval = 16 * 60
    static let unten = 36.0

    /// Bis wohin die Kurve reicht, hoechstens knapp ueber dem hoechsten Wert.
    static func oben(_ werte: [(zeit: Date, mgdl: Double)]) -> Double {
        max(207, (werte.map(\.mgdl).max() ?? 0) + 9)
    }

    /// Das gruene Band von 70 bis 180, von oben gemessen.
    static func band(_ werte: [(zeit: Date, mgdl: Double)], hoehe: Double) -> (oben: Double, hoehe: Double) {
        let ende = werte.map(\.zeit).max() ?? .distantPast
        let oben = oben(werte.filter { $0.zeit >= ende.addingTimeInterval(-dauer) })
        let anfang = y(Double(Zuckeranzeige.zielband.upperBound), oben, hoehe)
        return (oben: anfang, hoehe: max(0, y(Double(Zuckeranzeige.zielband.lowerBound), oben, hoehe) - anfang))
    }

    private static func y(_ mgdl: Double, _ oben: Double, _ hoehe: Double) -> Double {
        hoehe * (1 - (mgdl - unten) / (oben - unten))
    }

    /// Linienstuecke von links nach rechts. Ein einzelner Punkt ist auch ein Stueck.
    static func stuecke(_ werte: [(zeit: Date, mgdl: Double)], breite: Double, hoehe: Double) -> [[Punkt]] {
        guard let ende = werte.map(\.zeit).max(), breite > 0, hoehe > 0 else {
            return []
        }
        let beginn = ende.addingTimeInterval(-dauer)
        let gezeigte = werte.filter { $0.zeit >= beginn && $0.mgdl.isFinite }.sorted { $0.zeit < $1.zeit }
        let oben = oben(gezeigte)
        var stuecke: [[Punkt]] = []
        var davor: Date?
        for wert in gezeigte {
            let punkt = Punkt(
                x: wert.zeit.timeIntervalSince(beginn) / dauer * breite, y: y(wert.mgdl, oben, hoehe)
            )
            if let letzte = davor, wert.zeit.timeIntervalSince(letzte) <= luecke {
                stuecke[stuecke.count - 1].append(punkt)
            } else {
                stuecke.append([punkt])
            }
            davor = wert.zeit
        }
        return stuecke
    }
}

/// Wann die Live-Anzeige als veraltet gilt und wann sie weg muss (Bauplan T24).
enum Livezeiten {
    /// Der Sensor sendet nur alle 5 Minuten, der erste Wert kommt also etwas spaeter.
    static let nachDemAufwaermen: TimeInterval = 10 * 60
    /// Nach 8 Stunden beendet iOS sie, und der letzte Stand bliebe bis zu 4 Stunden stehen.
    static let hoechstens: TimeInterval = (7 * 60 + 45) * 60

    /// `nil`: Es gibt nichts, was veralten kann.
    static func veraltetAb(gemessen: Date?, waermtAufBis: Date?, sucheBis: Date?, jetzt: Date) -> Date? {
        if let bis = waermtAufBis?.addingTimeInterval(nachDemAufwaermen), jetzt < bis {
            return bis
        }
        if let sucheBis, jetzt < sucheBis {
            return sucheBis
        }
        return gemessen?.addingTimeInterval(Double(Zuckeranzeige.hoechstensMinuten) * 60)
    }

    static func laeuftZuLange(angelegt: Date, jetzt: Date) -> Bool {
        // Mit zurueckgestellter Uhr liegt der Beginn in der Zukunft. Dann lieber neu anlegen als stehen lassen.
        let alter = jetzt.timeIntervalSince(angelegt)
        return alter >= hoechstens || alter < -60
    }
}
