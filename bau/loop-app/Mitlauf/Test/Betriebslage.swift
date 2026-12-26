import Foundation
import Kern

/// Alles, was der Betrieb gerade von Sensor, Loop und iOS weiss, auf einem Blatt. Reine Werte, darum gefahrlos zwischen
/// Hauptthread und der Warteschlange des Kerns.
struct Betriebslage: Sendable {
    /// So weit zurueck liegen Werte bereit: 36 Stunden darf ein Eintrag alt sein, dazu etwas Luft.
    static let vorrat: TimeInterval = 40 * 3600
    static let kurve: TimeInterval = 6 * 3600

    /// Der letzte Messwert ueberhaupt, egal wie alt.
    var letzter: Zuckerwert?
    /// Die letzten 40 Stunden, der aelteste zuerst.
    var werte: [Zuckerwert] = []
    var anzahl = 0
    var zustand = Sensorzustand()
    var suche: Sensorsuche?
    var jeVerbunden = false
    var uhrFalsch = false
    var quelle = Lagenquelle()
    /// Wie auf dem Sperrbildschirm, solange der Kern nichts anderes sagt.
    var design = Livelage.jetzt.design
    var dunkel = Livelage.jetzt.dunkel
    var liveAnzeige = true

    var bluetooth: Bluetoothlage {
        quelle.bluetooth
    }

    func waermtAufBis(_ jetzt: Date) -> Date? {
        zustand.waermtAufBis(letzterWert: letzter?.zeit, jetzt: jetzt)
    }

    // MARK: Fuer den Kern

    func umwelt(jetzt: Date, zone: TimeZone) -> Umwelt {
        var umwelt = Umwelt()
        let stand = Sensorstand(letzter: letzter, zustand: zustand, suche: suche, jetzt: jetzt, zone: zone)
        umwelt.zucker = stand.zucker
        umwelt.sucheSeit = stand.sucheSeit
        umwelt.ersterWertGegen = stand.ersterWertGegen
        umwelt.sensorVerbunden = jeVerbunden
        umwelt.kurve = werte(von: jetzt.addingTimeInterval(-Self.kurve), bis: jetzt.addingTimeInterval(60)).compactMap { $0.messwert(zone) }
        umwelt.uhrFalsch = uhrFalsch
        umwelt.lagen = quelle.lagen(jetzt: jetzt)
        umwelt.zuckerwerte = anzahl
        umwelt.laeuftAb = quelle.bau.flatMap { Zeitpunkt(datum: $0.ablauf, zone: zone)?.tag }
        umwelt.liveAnzeige = liveAnzeige
        #if PRUEFBAU
        umwelt.fassung = "Prüfbau"
        #endif
        let werte = werte
        umwelt.zuckerUm = { zeit in
            Self.wert(um: zeit.datum, in: werte)?.messwert(zone)
        }
        return umwelt
    }

    private func werte(von: Date, bis: Date) -> [Zuckerwert] {
        werte.filter { $0.zeit >= von && $0.zeit <= bis }
    }

    /// Der letzte hoechstens 15 Minuten davor.
    private static func wert(um zeit: Date, in werte: [Zuckerwert]) -> Zuckerwert? {
        werte.last { $0.zeit <= zeit }.flatMap { Zuckeranzeige.zeigtZahl(gemessen: $0.zeit, jetzt: zeit) ? $0 : nil }
    }

    // MARK: Fuer die Live-Anzeige

    func livelage(_ jetzt: Date) -> Livelage {
        let waermt = waermtAufBis(jetzt)
        var lage = Livelage()
        lage.bluetoothAus = bluetooth == .aus
        lage.waermtAufBis = waermt
        if let suche, suche.laeuft(letzterWert: letzter?.zeit, waermtAuf: waermt != nil, bluetooth: bluetooth, jetzt: jetzt) {
            lage.sucheBis = suche.ende
        }
        lage.design = design
        lage.dunkel = dunkel
        return lage
    }

    /// Wann sich ohne neues Ereignis das naechste Mal etwas aendert: Ende der Suche oder des Aufwaermens.
    func naechsterWechsel(_ jetzt: Date) -> Date? {
        var zeiten: [Date] = []
        if let suche, !suche.hatErgebnis(letzterWert: letzter?.zeit), !suche.nichtGefundenGemeldet {
            zeiten.append(suche.ende)
        }
        if let bis = waermtAufBis(jetzt) {
            zeiten.append(bis.addingTimeInterval(Livezeiten.nachDemAufwaermen))
        }
        return zeiten.filter { $0 > jetzt }.min()
    }
}
