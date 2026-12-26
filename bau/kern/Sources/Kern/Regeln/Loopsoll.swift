import Foundation

/// Eine Dosis fuer Loops Speicher.
public struct Loopdosis: Equatable, Sendable {
    public enum Art: Equatable, Sendable {
        case bolus
        /// `.suspend`
        case pause
        /// `.tempBasal`
        case rate
    }

    /// Bleibt gleich, solange es dieselbe Dosis ist. Daran erkennt der Abgleich, was neu, geaendert oder weg ist.
    public let kennung: String
    public let art: Art
    public let beginn: Zeitpunkt
    /// Leer bei allem, was sofort abgegeben wurde.
    public let ende: Zeitpunkt?
    /// Wirklich abgegeben, in IE.
    public let menge: Double
    /// IE/h, bei einem Bolus 0.
    public let rate: Double
    /// Was der jetzt geltende Basalplan in diesem Stueck vorsieht, in IE/h. Bei einem Bolus 0.
    public let planrate: Double
    /// Steht an jeder Dosis. Ohne Sorte rechnet Loop mit NovoRapid.
    public let insulin: Insulinname
}

public struct Loopessen: Equatable, Sendable {
    public let kennung: String
    public let zeit: Zeitpunkt
    public let gramm: Int
    public let tempo: Tempo
}

/// Fuer `basalDeliveryState`: „Weniger“ oder „Mehr“, das gerade laeuft. Bei einer Pause oder ohne Umstellung wird er geleert.
public struct LaufendeRate: Equatable, Sendable {
    /// Die Rate von jetzt, in IE/h.
    public let rate: Double
    public let beginn: Zeitpunkt
    public let ende: Zeitpunkt
}

/// Was in Loops Speicher stehen soll (T13). Fehlendes und Geaendertes schreibt die Huelle, Ueberzaehliges mit
/// `test-` am Anfang loescht sie.
public struct Loopsoll: Equatable, Sendable {
    /// Aelteres fasst der Abgleich nicht an.
    public let ab: Zeitpunkt
    public let dosen: [Loopdosis]
    public let essen: [Loopessen]
    public let laufendeRate: LaufendeRate?
}

/// Alle Werte, die jetzt gelten. Sie gehen immer zusammen an Loop (T12).
public struct Loopwerte: Equatable, Sendable {
    public let werte: [Wertname: [Wertzeile]]
    public let insulin: Insulinname
    /// Abstand fuer Loops Zeitplaene, in Minuten. Hoechstens 14 Stunden, denn weiter gibt es in iOS keine Zeitzone.
    public let pumpenuhr: Int

    /// Fuer Loop zaehlt nur die Uhrzeit am Tag: Ganze Tage fallen weg. Der PC rechnet genauso.
    static func pumpenuhr(_ abstand: Int) -> Int {
        let tag = 1440
        let weiteste = 840
        if abstand > weiteste {
            return abstand - tag
        }
        return abstand < -weiteste ? abstand + tag : abstand
    }
}

extension Protokoll {
    /// `nil` in der Einrichtung. Halb gefuellte Werte lassen Loop abstuerzen, darum alle oder keine.
    func loopwerte(jetzt: Zeitpunkt) -> Loopwerte? {
        let geltende = Wertname.alle.compactMap { name in
            wert(name, um: jetzt).map { (name, $0) }
        }
        guard einrichtung == nil, geltende.count == Wertname.alle.count,
              let insulin = Staende.gilt(insulin, um: jetzt), let uhr = Staende.gilt(pumpenuhr, um: jetzt) else {
            return nil
        }
        return Loopwerte(
            werte: Dictionary(geltende, uniquingKeysWith: { erster, _ in erster }),
            insulin: insulin.name,
            pumpenuhr: Loopwerte.pumpenuhr(uhr.abstand)
        )
    }

    private func wert(_ name: Wertname, um zeit: Zeitpunkt) -> [Wertzeile]? {
        Staende.gilt(werte.filter { $0.name == name }, um: zeit)?.zeilen
    }

    /// Der Basalplan und die Uhr der Pumpe, die zu dieser Zeit galten.
    private func basalplan(um zeit: Zeitpunkt) -> Tagesplan? {
        guard let zeilen = wert(.basalrate, um: zeit), let uhr = Staende.gilt(pumpenuhr, um: zeit) else {
            return nil
        }
        return Tagesplan(zeilen, abstand: uhr.abstand)
    }

    // MARK: Die Soll-Liste

    /// - Parameter ohne: Eintraege, fuer die Loops Rechnung laeuft oder wartet. Sonst zaehlte die neue Dosis in
    ///   Loops Zahl schon als gegeben (T17).
    func loopsoll(jetzt: Zeitpunkt, ohne rechnungen: Set<UUID> = []) -> Loopsoll {
        let ab = jetzt.spaeter(um: .stunden(-36)) ?? jetzt
        let gueltige = eintraege.map(\.jetzt).filter { $0.geloescht == nil && !rechnungen.contains($0.id) }
        let plan = basalplan(um: jetzt)
        let stuecke = umstellungen.reversed().flatMap { umstellung in
            plan.map { self.stuecke(umstellung, plan: $0, jetzt: jetzt) } ?? []
        }
        return Loopsoll(
            ab: ab,
            dosen: (gueltige.flatMap(boli) + stuecke).filter { !($0.ende ?? $0.beginn).istVor(ab) },
            essen: gueltige.compactMap(Self.essen).filter { !$0.zeit.istVor(ab) },
            laufendeRate: laufendeRate(jetzt)
        )
    }

    private static func kennung(_ id: UUID, _ teil: String) -> String {
        "test-\(id.uuidString)-\(teil)"
    }

    static func essen(_ eintrag: Eintragsstand) -> Loopessen? {
        guard let zeit = eintrag.essenZeit, let gramm = eintrag.gramm, let tempo = eintrag.tempo else {
            return nil
        }
        return Loopessen(kennung: kennung(eintrag.id, "essen"), zeit: zeit, gramm: gramm, tempo: tempo)
    }

    /// Ein verzoegerter Bolus sind zwei Dosen: der Sofortteil ohne Ende, der spaetere mit. Ein Teil mit 0 IE entfaellt.
    private func boli(_ eintrag: Eintragsstand) -> [Loopdosis] {
        guard let dosis = eintrag.dosis, let insulin = Staende.gilt(insulin, um: eintrag.zeit) else {
            return []
        }
        let spaeter = eintrag.verzoegert?.spaeter ?? 0
        let teile: [(String, Double, Zeitpunkt?)] = [
            ("sofort", Menge.gerundet(dosis - spaeter), nil),
            ("spaeter", spaeter, eintrag.endeDesBolus),
        ]
        return teile.filter { $0.1 > 0 }.map { teil, menge, ende in
            Loopdosis(
                kennung: Self.kennung(eintrag.id, teil),
                art: .bolus,
                beginn: eintrag.zeit,
                ende: ende,
                menge: menge,
                rate: 0,
                planrate: 0,
                insulin: insulin.name
            )
        }
    }

    // MARK: Pause, Weniger, Mehr (T14)

    /// Wie viel bei dieser Umstellung wirklich fliesst.
    private struct Abgabe {
        let umstellung: Pumpenaenderung
        /// Prozent folgt dem Tagesprofil, das beim Beginn galt. Was geflossen ist, aendert ein neuer Plan nicht mehr.
        let damals: Tagesplan
        /// Bis hierher geht Prozent hoechstens, auch die vom Beginn.
        let grenze: Double

        func rate(um zeit: Zeitpunkt) -> Double {
            guard let prozent = umstellung.prozent else {
                // Eine Pause hat weder Prozent noch Rate.
                return umstellung.rate ?? 0
            }
            let plan = damals.wert(um: zeit)
            let anteil = Double(umstellung.art == .mehr ? 100 + prozent : 100 - prozent) / 100
            // Liegt schon der Plan ueber der Grenze, gibt die Pumpe weiter den Plan ab.
            return min(plan * anteil, max(plan, grenze))
        }
    }

    private func abgabe(_ umstellung: Pumpenaenderung) -> Abgabe? {
        guard let damals = basalplan(um: umstellung.beginn) else {
            return nil
        }
        let grenze = wert(.maximaleBasalrate, um: umstellung.beginn)?.first?.zahlen.first
        return Abgabe(umstellung: umstellung, damals: damals, grenze: grenze ?? 0)
    }

    /// Teilt an jeder Grenze des Basalplans. Eine laufende Pause geht bis jetzt, „Weniger“ und „Mehr“ bis zum Ende.
    private func stuecke(_ umstellung: Pumpenaenderung, plan: Tagesplan, jetzt: Zeitpunkt) -> [Loopdosis] {
        let beginn = umstellung.beginn
        let ende = ende(von: umstellung) ?? jetzt
        guard let abgabe = abgabe(umstellung), let insulin = Staende.gilt(insulin, um: beginn) else {
            return []
        }
        // Nur bei Prozent haengt die Menge am alten Plan.
        let alte = umstellung.prozent == nil ? [] : abgabe.damals.grenzen(zwischen: beginn, und: ende)
        let grenzen = (plan.grenzen(zwischen: beginn, und: ende) + alte).sorted { $0.istVor($1) }
        var anfaenge = [beginn]
        for grenze in grenzen where !(anfaenge.last?.istGleichzeitig(grenze) ?? true) {
            anfaenge.append(grenze)
        }
        return zip(anfaenge, anfaenge.dropFirst() + [ende]).enumerated().compactMap { nummer, stueck in
            let (von, bis) = stueck
            let rate = abgabe.rate(um: von)
            let planrate = plan.wert(um: von)
            // Ohne Dauer hielte Loop es fuer eine laufende Pause. Und eine Rate, die nichts aendert, liesse beim Rechnen
            // einen winzigen Rest, der Loop zu einer falschen Rueckschau bringt.
            guard von.istVor(bis), umstellung.art == .pausiert || abs(rate - planrate) >= 1e-9 else {
                return nil
            }
            return Loopdosis(
                kennung: Self.kennung(umstellung.id, String(nummer + 1)),
                art: umstellung.art == .pausiert ? .pause : .rate,
                beginn: von,
                ende: bis,
                menge: rate * von.dauer(bis: bis).inStunden,
                rate: rate,
                planrate: planrate,
                insulin: insulin.name
            )
        }
    }

    private func laufendeRate(_ jetzt: Zeitpunkt) -> LaufendeRate? {
        guard let umstellung = umstellung(um: jetzt), umstellung.art != .pausiert,
              let ende = ende(von: umstellung), let abgabe = abgabe(umstellung) else {
            return nil
        }
        return LaufendeRate(rate: abgabe.rate(um: jetzt), beginn: umstellung.beginn, ende: ende)
    }
}

extension Eintragsstand {
    /// Wann der spaetere Teil zu Ende ist. `nil` ohne Dauer: Dann zaehlt er sofort, damit kein Insulin verloren geht.
    var endeDesBolus: Zeitpunkt? {
        guard let verzoegert else {
            return nil
        }
        // Nach einem Abbruch zaehlt der gespeicherte Zeitpunkt, die Dauer ist gerundet.
        let geplant = zeit.spaeter(um: .minuten(Int((verzoegert.dauerH * 60).rounded())))
        guard let ende = verzoegert.abgebrochen ?? geplant, ende.istNach(zeit) else {
            return nil
        }
        return ende
    }
}
