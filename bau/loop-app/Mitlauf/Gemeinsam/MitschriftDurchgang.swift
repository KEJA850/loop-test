import Foundation
import Grundlage
import HealthKit
import LoopKit

/// Loops eigene Aufzeichnung. Hier wird nur gelesen.
protocol Durchgangsquelle: AnyObject {
    func executeDosingDecisionQuery(
        fromQueryAnchor queryAnchor: DosingDecisionStore.QueryAnchor?, limit: Int,
        completion: @escaping (DosingDecisionStore.DosingDecisionQueryResult) -> Void
    )
}

extension DosingDecisionStore: Durchgangsquelle {}

/// Wohin die Zeilen kommen: in der Testfassung in Tagesdateien, in der fertigen App in die eigene Kopie (F21).
protocol Durchgangsablage {
    /// Was an diesem Tag schon dasteht, leer, wenn es noch nichts gibt. `nil`: gerade nicht zu lesen.
    func zeilen(am tag: Tag) -> [String]?
    /// `nil`, wenn alles steht.
    func haengeAn(_ zeilen: [String], am tag: Tag) -> Plattenfehler?
}

/// Schreibt Loops Durchgaenge mit (Bauplan T10). Loop zeichnet jeden selbst auf, loescht ihn aber nach 7 Tagen.
///
/// Das darf Loop nie bremsen: Seine Meldung kommt auf seinem Rechenfaden, dort wird nur angestossen. Alles andere laeuft in
/// einer eigenen Warteschlange. Scheitert etwas, steht das nirgends, und der naechste Durchgang holt es nach.
final class MitschriftDurchgang: @unchecked Sendable {
    /// Eine Aufzeichnung ist gross, und Loops Datenbank hat nur einen Zugang fuer alle.
    private static let hoechstens = 20
    /// Aelteres hat Loop nicht mehr, 7 Tage beruehren hoechstens 8 Daten.
    private static let merktage = 8
    private static let nummer = "mitlauf.durchgang-nummer"
    private static let tage = "mitlauf.durchgang-tage"

    /// Ein Abholen, bis nichts mehr kommt.
    private struct Lauf {
        var nachDurchgang: Bool
        var neues = false
        var tage: Set<Tag> = []
    }

    private let quelle: any Durchgangsquelle
    private let ablage: any Durchgangsablage
    private let merker: UserDefaults
    private let zentrale: NotificationCenter
    private let melde: (String) -> Void
    private let schlange = DispatchQueue(label: "MitschriftDurchgang", qos: .utility)
    private var beobachter: (any NSObjectProtocol)?

    // Ab hier alles nur in `schlange`.
    private var lauf: Lauf?
    /// Ein Anstoss, der waehrend des Abholens kam, und ob er von einem Durchgang ist.
    private var nochmal: Bool?
    private var wartende: [() -> Void] = []
    /// So viele Durchgaenge hintereinander, zu denen Loop nichts aufgezeichnet hat.
    private var leere = 0
    private var vonVorn = false
    private var tagePruefen = true

    /// - Parameters:
    ///   - zentrale: wo Loop meldet, in der App immer `.default`.
    ///   - melde: eine Zeile fuers Startprotokoll, nie mit Werten.
    init(
        quelle: any Durchgangsquelle, ablage: any Durchgangsablage, merker: UserDefaults = .standard, zentrale: NotificationCenter = .default,
        melde: @escaping (String) -> Void
    ) {
        self.quelle = quelle
        self.ablage = ablage
        self.merker = merker
        self.zentrale = zentrale
        self.melde = melde
    }

    deinit {
        beobachter.map(zentrale.removeObserver)
    }

    /// Einmal beim App-Start, bevor Loop zum ersten Mal rechnet. Holt auch nach, was noch fehlt.
    func beginne() {
        // Nicht `LoopCompleted`, das kommt nach einem Fehler nicht (LoopDataManager.swift:497-512).
        beobachter = zentrale.addObserver(forName: .LoopDataUpdated, object: nil, queue: nil) { [weak self] meldung in
            let art = meldung.userInfo?[LoopDataManager.LoopUpdateContextKey] as? LoopDataManager.LoopUpdateContext.RawValue
            if art == LoopDataManager.LoopUpdateContext.loopFinished.rawValue {
                self?.stosseAn(nachDurchgang: true)
            }
        }
        stosseAn(nachDurchgang: false)
    }

    /// Ruft zurueck, sobald nichts mehr zu holen ist.
    func wennFertig(_ tu: @escaping () -> Void) {
        schlange.async { [self] in
            if lauf == nil {
                tu()
            } else {
                wartende.append(tu)
            }
        }
    }

    // MARK: Abholen

    private func stosseAn(nachDurchgang: Bool) {
        schlange.async { [weak self] in
            self?.hole(nachDurchgang: nachDurchgang)
        }
    }

    private func hole(nachDurchgang: Bool) {
        guard lauf == nil else {
            nochmal = nachDurchgang || nochmal ?? false
            return
        }
        lauf = Lauf(nachDurchgang: nachDurchgang)
        if tagePruefen {
            tagePruefen = false
            vonVorn = vonVorn || fehltEinTag
        }
        frage(ab: vonVorn ? nil : gemerkt)
    }

    /// `nil` heisst von vorn.
    private func frage(ab anker: DosingDecisionStore.QueryAnchor?) {
        if anker == nil {
            vonVorn = true
        }
        let anker = anker ?? DosingDecisionStore.QueryAnchor()
        quelle.executeDosingDecisionQuery(fromQueryAnchor: anker, limit: Self.hoechstens) { [weak self] ergebnis in
            guard let self else {
                return
            }
            schlange.async {
                self.nimm(ergebnis, nach: anker)
            }
        }
    }

    private func nimm(_ ergebnis: DosingDecisionStore.DosingDecisionQueryResult, nach anker: DosingDecisionStore.QueryAnchor) {
        guard case .success(let neuer, let aufzeichnungen) = ergebnis else {
            beende()
            return
        }
        guard neuer != anker else {
            allesGeholt(bis: anker)
            return
        }
        guard schreibe(aufzeichnungen.filter { $0.reason == "loop" }.compactMap(Durchgang.init)) else {
            tagePruefen = true
            beende()
            return
        }
        lauf?.neues = true
        // Von vorn gilt die Nummer erst am Ende. Stirbt die App vorher, faengt sie wieder von vorn an.
        if !vonVorn {
            gemerkt = neuer
            gemerkteTage.formUnion(lauf?.tage ?? [])
        }
        frage(ab: neuer)
    }

    private func allesGeholt(bis anker: DosingDecisionStore.QueryAnchor) {
        if vonVorn {
            vonVorn = false
            // Hat Loop gar nichts, bleibt die alte Nummer stehen. Daran faellt der Neuanfang spaeter auf.
            if let letzte = anker.nummer, letzte > 0 {
                if let bisher = gemerkt?.nummer, letzte < bisher {
                    melde("Loops Datenbank neu angefangen")
                    leere = 0
                }
                gemerkt = anker
            }
            gemerkteTage = lauf?.tage ?? []
        } else if lauf?.neues == true {
            leere = 0
        } else if lauf?.nachDurchgang == true {
            // Loop speichert zuerst und meldet dann. Zweimal nichts heisst, dass die Nummern nicht mehr passen. Hilft es nicht,
            // wird nicht jedes Mal wieder alles gelesen.
            leere += 1
            if leere == 2 {
                frage(ab: nil)
                return
            }
        }
        beende()
    }

    private func beende() {
        lauf = nil
        if let nachDurchgang = nochmal {
            nochmal = nil
            hole(nachDurchgang: nachDurchgang)
            return
        }
        let alle = wartende
        wartende = []
        alle.forEach { $0() }
    }

    // MARK: Schreiben

    /// Was schon dasteht, kommt nicht noch einmal dazu, auch nicht nach einem Absturz zwischen Schreiben und Merken.
    private func schreibe(_ durchgaenge: [Durchgang]) -> Bool {
        let je = Dictionary(grouping: durchgaenge, by: \.zeit.tag)
        for (tag, neue) in je.sorted(by: { $0.key < $1.key }) {
            guard let da = ablage.zeilen(am: tag).map(Set.init), ablage.haengeAn(neue.map(\.zeile).filter { !da.contains($0) }, am: tag) == nil else {
                return false
            }
            lauf?.tage.insert(tag)
        }
        return true
    }

    /// Fehlt eine der letzten Dateien oder steht nur Unsinn darin, hat Loop die Durchgaenge vielleicht noch.
    private var fehltEinTag: Bool {
        gemerkteTage.contains { tag in
            ablage.zeilen(am: tag).map { !Durchgang.gibtEs(am: tag, in: $0) } ?? false
        }
    }

    // MARK: Kleine Merker. Fehlt einer oder hat er den falschen Typ, geht es von vorn los.

    private var gemerkt: DosingDecisionStore.QueryAnchor? {
        get { (merker.object(forKey: Self.nummer) as? Int).flatMap { DosingDecisionStore.QueryAnchor(rawValue: ["modificationCounter": Int64($0)]) } }
        set { merker.set(newValue?.nummer, forKey: Self.nummer) }
    }

    private var gemerkteTage: Set<Tag> {
        get { Set((merker.object(forKey: Self.tage) as? [String] ?? []).compactMap(Tag.init(text:))) }
        set { merker.set(newValue.sorted().suffix(Self.merktage).map(\.text), forKey: Self.tage) }
    }
}

private extension DosingDecisionStore.QueryAnchor {
    var nummer: Int? {
        (rawValue["modificationCounter"] as? Int64).map(Int.init)
    }
}

extension Durchgang {
    /// Nur abgelesen, nichts dazugerechnet. `nil`: keine Zeit, die sich aufschreiben laesst.
    init?(_ d: StoredDosingDecision) {
        // Der Abstand zur Weltzeit gehoert zum Durchgang, nicht zum Moment des Abholens.
        guard let zeit = Zeitpunkt(datum: d.date, zone: d.controllerTimeZone) else {
            return nil
        }
        self.init(zeit: zeit)
        zuckerZeit = d.historicalGlucose?.last.flatMap { Zeitpunkt(datum: $0.startDate, zone: d.controllerTimeZone) }
        bekannt = zuckerZeit == nil ? nil : d.historicalGlucose?.count
        insulinAktiv = d.insulinOnBoard?.value
        essenAktiv = d.carbsOnBoard?.quantity.doubleValue(for: .gram())

        let bolusLaeuft = LoopWarning.bolusInProgress.issue.id
        // Loop schreibt den ersten Fehler zweimal hinein (LoopDataManager.swift:1008 und :510).
        grund = d.errors.first.map(Self.name) ?? d.warnings.first { $0.id == bolusLaeuft }?.id
        // Nach einem Fehler steht hier noch, was beim letzten Mal herauskam (LoopDataManager.swift:1164-1165).
        if grund == nil || grund == bolusLaeuft {
            let punkte = d.predictedGlucose?.map { $0.quantity.doubleValue(for: .milligramsPerDeciliter) }
            ende = punkte?.last
            tief = punkte?.min()
        }
        if grund == nil, let automatik = d.automaticDoseRecommendation?.basalAdjustment {
            rate = automatik.unitsPerHour
            dauer = automatik.duration / 60
        }
    }

    /// Nur bei diesen zwei sagt erst die Einzelheit, was fehlt.
    private static func name(_ fehler: StoredDosingDecision.Issue) -> String {
        guard ["missingDataError", "configurationError"].contains(fehler.id), let einzelheit = fehler.details?["detail"] else {
            return fehler.id
        }
        return fehler.id + ":" + einzelheit
    }
}
