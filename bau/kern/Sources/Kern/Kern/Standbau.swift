import Foundation

/// Baut aus Protokoll und Umwelt den Stand fuer die Seite. Reines Rechnen, hier wird nichts gemerkt.
struct Standbau {
    /// So lange sucht iOS nach einem Sensor, dann steht „Kein Sensor gefunden“ da.
    private static let suchdauer = Dauer.minuten(15)
    private static let lernzeit = Dauer.stunden(24)
    /// Was Loop fuer TIEF und HOCH speichert, und die Grenzen des Sensors.
    private static let messbereich = 40...400
    private static let laengsteKurve = 100
    /// Nach so langer Zeit bittet die App, wieder Daten zu senden (T23).
    private static let sendenNach = Dauer.tage(3)

    /// Was von allem, das gerade gilt, oben auf „Heute“ steht (T23). Das Oberste gewinnt.
    private static let rang = [
        "bluetooth_aus", "bluetooth_verboten", "uhr_falsch", "aenderung_fehlt", "uhr_neu", "laeuft_bald_ab", "zucker_steigt", "senden",
        "update", "mitteilungen_aus",
    ]

    let lage: Lage
    let eigenes: Eigenes
    let gesendet: Gesendet
    let sendestand: Sendestand?
    /// `nil`, wenn eine Rechnung laeuft, der letzte Abgleich etwas noch nicht kennt oder zu lange her ist.
    let wirkung: Wirkung?

    private var umwelt: Umwelt {
        lage.umwelt
    }

    func nachricht(
        _ zustand: Kernzustand, laufend: Int, anlass: Anlass, antwort: Antwort?, ereignis: Ereignis?, sicherung: OffeneEingabe
    ) -> Nachricht {
        guard case .bereit(let roh) = zustand else {
            return leer(.unlesbar, nil, laufend, anlass, antwort, ereignis, sicherung)
        }
        let p = roh.ohneHaengende(umwelt.rechnungen)
        var n = leer(p.einrichtung == nil ? .bereit : .einrichtung, p, laufend, anlass, antwort, ereignis, sicherung)
        n.stand = p.stand
        n.zucker = zuckerfeld
        n.kurve = zuckerfeld.zustand == "kein_sensor" ? [] : kurve
        n.sensor = Nachricht.Sensor(
            verbunden: umwelt.sensorVerbunden,
            suche: sucht,
            nichtGefunden: nichtGefunden,
            ersterWertGegen: umwelt.ersterWertGegen.flatMap { Zeitpunkt(datum: $0, zone: lage.zone) }
        )
        n.eigenes = eigenes
        if let bild = eigenes.bild, !umwelt.bildDa(bild) {
            n.eigenes?.bild = nil
        }
        n.einrichtung = p.einrichtung
        guard p.einrichtung == nil else {
            return n
        }
        n.testBeginn = p.testBeginn
        n.protokoll = Protokollfeld(p) { id in
            sendestand?.stand(derNotiz: id, gesendet: gesendet.zuletzt) ?? .nein
        }
        n.wirkt = wirkt
        n.daten = daten(p)
        return n
    }

    private func leer(
        _ zustand: Nachricht.Zustand, _ p: Protokoll?, _ laufend: Int, _ anlass: Anlass, _ antwort: Antwort?, _ ereignis: Ereignis?,
        _ sicherung: OffeneEingabe
    ) -> Nachricht {
        let lagen = zustand == .bereit ? p.map(lagen) ?? [] : []
        return Nachricht(
            laufend: laufend,
            anlass: anlass,
            antwort: antwort.flatMap { Nachricht.Antwortfeld($0) },
            ereignis: ereignis?.alsFeld,
            zustand: zustand,
            stand: nil,
            uhr: Nachricht.Uhrfeld(jetzt: lage.jetzt, heute: lage.jetzt.tag, zonen: Zonenzeile.liste(lage, p)),
            app: Nachricht.App(fassung: String(umwelt.fassung.prefix(40)), laeuftAb: umwelt.laeuftAb ?? lage.jetzt.tag),
            lagen: lagen,
            hinweis: Self.rang.first { lagen.contains($0) },
            sicherung: Nachricht.Sicherungsfeld(folge: sicherung.folge, inhalt: sicherung.inhalt, erledigt: sicherung.erledigt)
        )
    }

    // MARK: Lagen

    private func lagen(_ p: Protokoll) -> [String] {
        // Wann zuletzt gesendet wurde, weiss nur der Kern.
        var gelten = Set(umwelt.lagen.subtracting([.senden]).map(\.rawValue))
        if let zuletzt = gesendet.zuletzt?.um ?? p.testBeginn, zuletzt.dauer(bis: lage.jetzt) >= Self.sendenNach {
            gelten.insert("senden")
        }
        if umwelt.uhrFalsch {
            gelten.insert("uhr_falsch")
        }
        if p.merker.aenderungFehlt != nil {
            gelten.insert("aenderung_fehlt")
        }
        if p.uhrNeu(lage) {
            gelten.insert("uhr_neu")
        }
        let lernt = p.testBeginn.map { $0.dauer(bis: lage.jetzt) < Self.lernzeit } ?? false
        return Self.rang.filter(gelten.contains) + (lernt ? ["lernt"] : [])
    }

    // MARK: Zucker und Sensor

    /// Kam seit dem Beginn der Suche nichts Neues? Jedes Mal neu gerechnet, gemerkt wird nichts.
    private var sucheOhneErgebnis: Dauer? {
        guard let seit = umwelt.sucheSeit, case .alt = umwelt.zucker else {
            return nil
        }
        return .tausendstel(Int(((lage.jetzt.datum.timeIntervalSince(seit)) * 1000).rounded()))
    }

    private var bluetoothFehlt: Bool {
        !umwelt.lagen.isDisjoint(with: [.bluetoothAus, .bluetoothVerboten])
    }

    private var sucht: Bool {
        sucheOhneErgebnis.map { $0 <= Self.suchdauer && !bluetoothFehlt } ?? false
    }

    private var nichtGefunden: Bool {
        sucheOhneErgebnis.map { $0 > Self.suchdauer || bluetoothFehlt } ?? false
    }

    private var zuckerfeld: Nachricht.Zuckerfeld {
        switch umwelt.zucker {
        case .frisch(let messung, let pfeil, let wort) where !liegtInDerZukunft(messung.zeit):
            guard let wert = Self.zahl(messung) else {
                return Nachricht.Zuckerfeld(zustand: Self.art(messung), zeit: messung.zeit)
            }
            return Nachricht.Zuckerfeld(zustand: "wert", wert: wert, pfeil: pfeil, wort: wort ?? "", zeit: messung.zeit)
        case .waermt(let letzter):
            return Nachricht.Zuckerfeld(zustand: "waermt", letzter: letzter.map(Self.letzter))
        case .frisch, .alt:
            let letzter = umwelt.zucker.letzter.map(Self.letzter)
            let zustand = sucht ? "suche" : letzter == nil ? "kein_sensor" : "alt"
            return Nachricht.Zuckerfeld(zustand: zustand, letzter: letzter)
        }
    }

    /// Jemand hat die Uhr zurueckgestellt. Wie alt der Wert ist, weiss dann niemand.
    private func liegtInDerZukunft(_ zeit: Zeitpunkt) -> Bool {
        lage.jetzt.dauer(bis: zeit) > .minuten(1)
    }

    private static func letzter(_ messung: Messwert) -> Nachricht.Letzter {
        Nachricht.Letzter(art: art(messung), wert: zahl(messung), zeit: messung.zeit)
    }

    private static func art(_ messung: Messwert) -> String {
        switch messung.art {
        case .zahl(let zahl) where zahl < messbereich.lowerBound: return "tief"
        case .zahl(let zahl) where zahl > messbereich.upperBound: return "hoch"
        case .zahl: return "wert"
        case .tief: return "tief"
        case .hoch: return "hoch"
        }
    }

    /// Ausserhalb des Messbereichs steht nie eine Zahl da, denn der Sensor hat sie nie gemessen.
    private static func zahl(_ messung: Messwert) -> Int? {
        guard case .zahl(let zahl) = messung.art, messbereich.contains(zahl) else {
            return nil
        }
        return zahl
    }

    private var kurve: [Nachricht.Kurvenpunkt] {
        umwelt.kurve.suffix(Self.laengsteKurve).map { messung in
            let wert: Int
            switch messung.art {
            case .zahl(let zahl): wert = min(max(zahl, Self.messbereich.lowerBound), Self.messbereich.upperBound)
            case .tief: wert = Self.messbereich.lowerBound
            case .hoch: wert = Self.messbereich.upperBound
            }
            return Nachricht.Kurvenpunkt(zeit: messung.zeit, wert: wert)
        }
    }

    // MARK: Wirkt noch, Daten

    private var wirkt: Nachricht.Wirkt? {
        guard let wirkung, let um = Zeitpunkt(datum: wirkung.um, zone: lage.zone) else {
            return nil
        }
        return Nachricht.Wirkt(
            um: um,
            insulin: Self.gerundet(wirkung.insulin, 10),
            essen: Self.gerundet(wirkung.essen, 1),
            insulinKurve: wirkung.insulinKurve.map { Self.gerundet($0, 100) },
            essenKurve: wirkung.essenKurve.map { Self.gerundet($0, 100) }
        )
    }

    /// Zur naechsten Stufe. Nur hier wird gerundet, Loop liefert alle Stellen, und die Seite zeigt, was kommt.
    private static func gerundet(_ zahl: Double, _ stufen: Double) -> Double {
        let neu = (zahl * stufen).rounded() / stufen
        // Aus -0,04 wird 0. Sonst stuende da „−0“.
        return neu == 0 ? 0 : neu
    }

    private func daten(_ p: Protokoll) -> Nachricht.Daten? {
        guard let sendestand, let beginn = p.testBeginn else {
            return nil
        }
        let neu = sendestand.neuSeit(gesendet.zuletzt)
        return Nachricht.Daten(
            zuletztGesendet: gesendet.zuletzt?.um,
            neuSeitdem: Nachricht.Daten.Neu(alles: neu.alles, eintraege: neu.eintraege, notizen: neu.notizen, sonst: neu.sonst),
            testEnde: sendestand.testEnde(gesendet.ende),
            tageImTest: max(0, lage.jetzt.tag.nummer - beginn.tag.nummer + 1),
            zuckerwerte: max(0, umwelt.zuckerwerte)
        )
    }
}
