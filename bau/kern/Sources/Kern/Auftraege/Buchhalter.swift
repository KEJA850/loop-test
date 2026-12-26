import Foundation

/// Die Antwort auf einen Auftrag.
public struct Antwort: Equatable, Sendable {
    /// Leer, wenn der Auftrag keine lesbare Nummer hatte oder aus der App selbst kam.
    public let nummer: UUID?
    public let auftrag: String
    public let ok: Bool
    /// Dieselbe Nummer mit demselben Inhalt war schon gebucht.
    public let schonGebucht: Bool
    /// Es steht etwas Neues auf der Platte.
    public let geschrieben: Bool
    public let grund: Ablehnungsgrund?
    public let was: String?
    public let id: UUID?
}

public enum Kernzustand: Equatable, Sendable {
    /// Alles, was sie eingetragen hat, steht genau so auf der Platte.
    /// Laeuft noch die Einrichtung, ist `einrichtung` gefuellt.
    case bereit(Protokoll)
    /// Nichts lesbar. Dann steht statt jeder Seite nur „schreib Kevin“ da (T10).
    case unlesbar
}

/// Auf jeden Auftrag kommt immer der ganze Stand mit.
public struct Rueckmeldung: Equatable, Sendable {
    public let antwort: Antwort
    public let zustand: Kernzustand
    /// Was nach der Antwort zu tun ist. Nur wenn wirklich etwas gebucht ist.
    public let nachher: Nachher
}

/// Fuehrt Buch. Als Einziger liest und schreibt er das Protokoll.
///
/// Alle Auftraege gehen durch eine Warteschlange, einer nach dem anderen, in der Reihenfolge, in der sie kommen.
/// Ein neuer Stand gilt erst, wenn er auf der Platte steht. Es darf nur einen Buchhalter je Ordner geben.
public final class Buchhalter: @unchecked Sendable {
    // Alles hier unten wird nur in `schlange` angefasst.
    private let schlange = DispatchQueue(label: "Kern.Buchhalter", qos: .userInitiated)
    /// Antworten kommen von hier, damit der Empfaenger gleich wieder fragen darf.
    private let antworten = DispatchQueue(label: "Kern.Antworten", qos: .userInitiated)
    private let platte: any Platte
    private let uhr: Uhr
    private let handlungen: Handlungen
    private let melde: @Sendable (String) -> Void
    private var ablage: Ablage<Protokoll>
    /// Der letzte bestaetigte Stand.
    private var protokoll: Protokoll?
    /// Vor dem naechsten Auftrag zuerst lesen.
    private var mussLesen = true
    private var sicherungen: Ablage<Sicherung>
    /// Was in `sicherung.json` steht. `nil`: noch nicht gelesen oder gerade nicht zu oeffnen.
    private var gesichert: Rest?
    /// Wechselte das iPhone die Zeitzone und das Schreiben ging nicht, bleibt die Zeit des Wechsels trotzdem richtig.
    private var gemerkterWechsel: Zeitzonenliste.Stand?
    /// Damit eine gesperrte Datei nicht jede Minute eine Zeile ergibt.
    private var zuletztGemeldet: [Dateimeldung] = []

    /// Nach einem Schaden springt die Standnummer so weit. Sonst haette die Seite vielleicht schon einen
    /// anderen Stand mit derselben Nummer gesehen.
    private static let sprung = 100

    private static let sicherung = "sicherung"

    /// So oft darf die Seite mit derselben Eingabe laden, ohne je zu zeichnen.
    private static let ladeversuche = 2

    /// Erst nach dem ersten Entsperren aufrufen (T13). `melde` bekommt Zeilen fuers Startprotokoll, ohne Werte darin.
    public init(
        platte: any Platte, uhr: Uhr, handlungen: Handlungen = .alle, melde: @escaping @Sendable (String) -> Void
    ) {
        self.uhr = uhr
        self.handlungen = handlungen
        self.melde = melde
        self.platte = platte
        ablage = Ablage(platte: platte, name: "protokoll", fruehereStaende: 3, ohneLesbarenStand: .nichtsAnfassen)
        sicherungen = Ablage(platte: platte, name: Self.sicherung, fruehereStaende: 0, ohneLesbarenStand: .nichtsAnfassen)
        schlange.sync {
            liesWennNoetig()
        }
    }

    // MARK: Von aussen

    public var zustand: Kernzustand {
        schlange.sync {
            liesWennNoetig()
            return jetzigerZustand
        }
    }

    /// Diese Dateien teilt „Dateien an Kevin senden“.
    public var dateinamen: [String] {
        schlange.sync { ablage.dateinamen }
    }

    /// Bucht und wartet, bis es auf der Platte steht. Nicht aus `melde` heraus aufrufen.
    public func nimm(_ daten: Data, umwelt: Umwelt = Umwelt()) -> Rueckmeldung {
        schlange.sync { verarbeite(daten, umwelt) }
    }

    /// Bucht, ohne zu warten. Die Antworten kommen in der Reihenfolge der Auftraege.
    public func nimm(_ daten: Data, antwort: @escaping @Sendable (Rueckmeldung) -> Void) {
        schlange.async {
            let rueckmeldung = self.verarbeite(daten, Umwelt())
            self.antworten.async {
                antwort(rueckmeldung)
            }
        }
    }

    /// Fuer das, was nie von der Seite kommt, zum Beispiel Loops Zahl.
    public func bucheAusDerApp(_ handlung: some Handlung, umwelt: Umwelt = Umwelt()) -> Rueckmeldung {
        let art = type(of: handlung)
        return schlange.sync {
            bearbeite(nummer: nil, name: art.name, nachher: art.nachher, umwelt) { alt, lage in
                Buchung.buche(handlung, in: alt, lage: lage)
            }
        }
    }

    /// Beim App-Start geschieht es von selbst. Aufrufen, wenn iOS eine neue Zeitzone meldet.
    public func pruefeZeitzone(umwelt: Umwelt = Umwelt()) {
        schlange.sync {
            liesWennNoetig()
            merkeZeitzone(umwelt)
        }
    }

    /// Die angefangene Eingabe: Datei oder `rest`, es gilt die hoehere Folge. `nil`, solange das Protokoll unlesbar ist.
    public var eingabe: Rest? {
        schlange.sync {
            liesWennNoetig()
            return jetzigeEingabe
        }
    }

    /// Was die Seite nach dem Laden wieder aufmacht (bruecke.md 6.3). Danach prueft sie selbst noch jedes Feld.
    /// - Parameter versuche: das wievielte Laden, ohne dass sie je gezeichnet hat.
    /// - Parameter lieblingsessen: Kennungen aus `eigenes.json`.
    public func eingabeFuerDieSeite(versuche: Int, lieblingsessen: Set<UUID>, umwelt: Umwelt = Umwelt()) -> OffeneEingabe {
        schlange.sync {
            liesWennNoetig()
            guard case .bereit(let p) = jetzigerZustand, let jetzige = jetzigeEingabe else {
                return OffeneEingabe(folge: 0, inhalt: nil, erledigt: [])
            }
            // Laesst sich die Datei gerade nicht lesen, waere sie vielleicht die juengere. Dann lieber nichts zeigen.
            guard gesichert != nil, jetzige.inhalt != nil else {
                return OffeneEingabe(folge: jetzige.folge, inhalt: nil, erledigt: [])
            }
            // Zweimal geladen, nie „gezeichnet“ gehoert: Vielleicht stuerzt die Seite genau an ihr ab.
            let pruefung = versuche > Self.ladeversuche ? .passtNicht : p.pruefe(jetzige, lieblingsessen: lieblingsessen)
            switch pruefung {
            case .offen(let erledigt):
                return OffeneEingabe(folge: jetzige.folge, inhalt: jetzige.inhalt, erledigt: erledigt)
            case .gebucht:
                return OffeneEingabe(folge: jetzige.folge, inhalt: nil, erledigt: [])
            case .passtNicht:
                verwirfOffeneEingabe(umwelt)
                return OffeneEingabe(folge: jetzigeEingabe?.folge ?? jetzige.folge, inhalt: nil, erledigt: [])
            }
        }
    }

    /// Die Seite kommt mit der angefangenen Eingabe nicht zurecht. Sie ist weg, und das steht danach da.
    public func verwirfEingabe(umwelt: Umwelt = Umwelt()) {
        schlange.sync {
            liesWennNoetig()
            verwirfOffeneEingabe(umwelt)
        }
    }

    /// Sichert die angefangene Eingabe in ihre eigene kleine Datei. Das ist keine Buchung.
    /// `false`: nicht gesichert. Eine ueberholte Folge schreibt nichts und ist kein Fehler.
    public func sichere(_ eingabe: Rest) -> Bool {
        schlange.sync {
            liesWennNoetig()
            guard let jetzige = jetzigeEingabe, gesichert != nil, let lage = uhr.lage else {
                return false
            }
            guard eingabe.folge > jetzige.folge, !istSchonGebucht(eingabe) else {
                return true
            }
            let geschrieben = sicherungen.schreibe(Sicherung(eingabe), jetzt: lage.jetzt) == .gespeichert
            // Nach einem Fehler zaehlt, was wirklich in der Datei steht. Das naechste Mal wird sie neu gelesen.
            gesichert = geschrieben ? eingabe : nil
            return geschrieben
        }
    }

    // MARK: In der Warteschlange

    private var jetzigeEingabe: Rest? {
        guard case .bereit(let p) = jetzigerZustand else {
            return nil
        }
        guard let gesichert, gesichert.folge > p.rest.folge else {
            return p.rest
        }
        return gesichert
    }

    /// Ist das Blatt schon gebucht, lag diese Sicherung nur noch in der Reihe. Was jetzt offen ist, steht in `rest`.
    private func istSchonGebucht(_ eingabe: Rest) -> Bool {
        guard case .bereit(let p) = jetzigerZustand, let haupt = eingabe.teile.first(where: { $0.teil == "haupt" }) else {
            return false
        }
        return p.gebucht.contains { $0.nummer.uuidString == haupt.nummer }
    }

    private var jetzigerZustand: Kernzustand {
        guard !mussLesen, let protokoll else {
            return .unlesbar
        }
        return .bereit(protokoll)
    }

    private func verarbeite(_ daten: Data, _ umwelt: Umwelt) -> Rueckmeldung {
        let nummer = Auftrag.nummer(daten)
        let name = Auftrag.name(daten)
        do throws(Ablehnung) {
            let auftrag = try Auftrag(daten: daten, handlungen: handlungen)
            return bearbeite(nummer: nummer, name: name, nachher: type(of: auftrag.handlung).nachher, umwelt) { alt, lage in
                Buchung.buche(auftrag, in: alt, lage: lage)
            }
        } catch {
            meldeAblehnung(name, error)
            liesWennNoetig()
            merkeZeitzone(umwelt)
            return rueckmeldung(nummer, name, ablehnung: error)
        }
    }

    private func lageZumBuchen(_ umwelt: Umwelt) -> Lage? {
        var lage = uhr.lage
        lage?.umwelt = umwelt
        if let gesichert {
            lage?.gesicherteFolge = gesichert.folge
        }
        return lage
    }

    private func bearbeite(
        nummer: UUID?, name: String, nachher: Nachher, _ umwelt: Umwelt, _ buche: (Protokoll, Lage) -> Buchung
    ) -> Rueckmeldung {
        liesWennNoetig()
        guard case .bereit(let bisher) = jetzigerZustand else {
            return rueckmeldung(nummer, name, ablehnung: Ablehnung(.falschePhase, "unlesbar"))
        }
        guard let lage = lageZumBuchen(umwelt) else {
            return rueckmeldung(nummer, name, ablehnung: Ablehnung(.veraltet, "uhr"))
        }
        // Eine neue Zeitzone kommt im selben Schreiben mit. Wird keines daraus, schreibt er sie danach fuer sich.
        switch buche(mitZeitzone(bisher, lage), lage) {
        case .neu(let neu, let id):
            guard speichere(neu, lage) else {
                merkeZeitzone(umwelt)
                return rueckmeldung(nummer, name, ablehnung: Ablehnung(.speichern))
            }
            // Hat sie auf den Hinweis nur bestaetigt, was schon galt, hat Loop nichts zu tun.
            let noetig = nachher == .werte && neu.hatDieselbenWerte(wie: bisher) ? .nichts : nachher
            return rueckmeldung(nummer, name, geschrieben: true, id: id, nachher: noetig)
        case .schonGebucht(let id):
            merkeZeitzone(umwelt)
            return rueckmeldung(nummer, name, schonGebucht: true, id: id)
        case .nichtsGeaendert(let id):
            merkeZeitzone(umwelt)
            return rueckmeldung(nummer, name, id: id)
        case .abgelehnt(let ablehnung):
            merkeZeitzone(umwelt)
            meldeAblehnung(name, ablehnung)
            return rueckmeldung(nummer, name, ablehnung: ablehnung)
        }
    }

    /// Schreibt eine neue Zeitzone fuer sich. Geht es nicht, versucht er es beim naechsten Anlass wieder.
    private func merkeZeitzone(_ umwelt: Umwelt) {
        guard case .bereit(let alt) = jetzigerZustand, let lage = uhr.lage else {
            return
        }
        let neu = mitZeitzone(alt, lage)
        if neu != alt {
            _ = speichere(alsNaechster(neu.ohneHaengende(umwelt.rechnungen), lage), lage)
        }
    }

    /// „Veraltet“ kommt im Alltag vor, die Seite schickt den Auftrag dann noch einmal. Alles andere will Kevin wissen.
    private func meldeAblehnung(_ name: String, _ ablehnung: Ablehnung) {
        guard ablehnung.grund != .veraltet else {
            return
        }
        let was = ablehnung.was.map { " " + $0 } ?? ""
        melde("Auftrag \(name) abgelehnt: \(ablehnung.grund.rawValue)\(was)")
    }

    private func rueckmeldung(
        _ nummer: UUID?, _ name: String, schonGebucht: Bool = false, geschrieben: Bool = false, id: UUID? = nil,
        nachher: Nachher = .nichts, ablehnung: Ablehnung? = nil
    ) -> Rueckmeldung {
        let antwort = Antwort(
            nummer: nummer,
            auftrag: name,
            ok: ablehnung == nil,
            schonGebucht: schonGebucht,
            geschrieben: geschrieben,
            grund: ablehnung?.grund,
            was: ablehnung?.was,
            id: id
        )
        return Rueckmeldung(antwort: antwort, zustand: jetzigerZustand, nachher: nachher)
    }

    // MARK: Lesen

    private func liesWennNoetig() {
        guard let lage = uhr.lage else {
            return
        }
        if mussLesen {
            liesProtokoll(lage)
        }
        if gesichert == nil, case .bereit(let p) = jetzigerZustand {
            liesSicherung(p, lage)
        }
    }

    private func meldeDateien(_ meldungen: [Dateimeldung]) {
        guard meldungen != zuletztGemeldet else {
            return
        }
        zuletztGemeldet = meldungen
        for meldung in meldungen {
            melde(Self.zeile(meldung))
        }
    }

    private func liesSicherung(_ p: Protokoll, _ lage: Lage) {
        switch sicherungen.lies(jetzt: lage.jetzt).ergebnis {
        case .neu:
            gesichert = Rest(folge: 0, inhalt: nil)
        case .da(let sicherung, _):
            gesichert = sicherung.eingabe
        case .nichtLesbar(vorlaeufig: true):
            break
        case .nichtLesbar(vorlaeufig: false):
            legeSicherungWeg(p, lage)
        }
    }

    /// Die Eingabe ist verloren, und das muss dastehen. Zuerst der Satz auf die Platte, dann erst umbenennen:
    /// Endet die App dazwischen, faengt der naechste Start noch einmal von vorne an.
    private func legeSicherungWeg(_ p: Protokoll, _ lage: Lage) {
        let datei = platte.lies(Self.sicherung + ".json")
        guard case .inhalt = datei else {
            // Eben ging es noch. Dann beim naechsten Mal, sonst fiele die Eingabe weg, ohne dass es jemand sagt.
            return
        }
        if gilt(datei, vor: p.rest) {
            let folge = Sicherung.folge(datei)
            var neu = p
            neu.stand += 1
            neu.geschrieben = lage.jetzt
            neu.merker.aenderungFehlt = lage.jetzt
            let naechste = max(folge ?? p.rest.folge, p.rest.folge) + 1
            neu.rest = Rest(folge: min(naechste, Rest.erlaubteFolge.upperBound), inhalt: nil)
            guard speichere(neu, lage) else {
                return
            }
        }
        sicherungen = Ablage(platte: platte, name: Self.sicherung, fruehereStaende: 0, ohneLesbarenStand: .neuBeginnen)
        let gelesen = sicherungen.lies(jetzt: lage.jetzt)
        meldeDateien(gelesen.meldungen)
    }

    /// Zuerst der Satz und die hoehere Folge ins Protokoll, dann erst umbenennen. Endet die App dazwischen,
    /// ist die Datei schon die aeltere und kommt nie mehr zum Zug.
    private func verwirfOffeneEingabe(_ umwelt: Umwelt) {
        guard case .bereit(let p) = jetzigerZustand, let jetzige = jetzigeEingabe, let lage = uhr.lage else {
            return
        }
        var neu = alsNaechster(mitZeitzone(p, lage).ohneHaengende(umwelt.rechnungen), lage)
        neu.merker.aenderungFehlt = lage.jetzt
        neu.rest = Rest(folge: min(jetzige.folge + 1, Rest.erlaubteFolge.upperBound), inhalt: nil)
        melde("Angefangene Eingabe passte nicht")
        guard speichere(neu, lage) else {
            return
        }
        _ = sicherungen.legeBeiseite(jetzt: lage.jetzt)
    }

    /// Haette die Datei gegolten? Laesst sich nicht einmal ihre Folge lesen, zaehlt sie als die juengere.
    private func gilt(_ datei: Lesung, vor rest: Rest) -> Bool {
        guard case .inhalt = datei else {
            return false
        }
        return Sicherung.folge(datei).map { $0 > rest.folge } ?? true
    }

    /// Passt der Inhalt von `rest` nicht, gilt er als leer und alles andere weiter. Der Satz kommt nur, wenn genau
    /// diese Eingabe gegolten haette. Das geht nur vor dem ersten eigenen Schreiben, danach sieht man es nicht mehr.
    private func pruefeRest(_ p: inout Protokoll, _ lage: Lage) {
        guard Sicherung.verstoss(p.rest.inhalt) != nil else {
            return
        }
        p.rest.inhalt = nil
        if !gilt(platte.lies(Self.sicherung + ".json"), vor: p.rest) {
            p.merker.aenderungFehlt = lage.jetzt
            melde("Angefangene Eingabe aus einer anderen Fassung")
        }
    }

    private func liesProtokoll(_ lage: Lage) {
        let gelesen = ablage.lies(jetzt: lage.jetzt)
        meldeDateien(gelesen.meldungen)
        switch gelesen.ergebnis {
        case .neu:
            // Waren schon Eintraege da und sind alle Dateien weg, gilt der Stand im Kopf.
            mussLesen = false
            protokoll = protokoll ?? neuesProtokoll(lage)
        case .da(let gefunden, let letzteAenderungFehlt):
            mussLesen = false
            if let bekannt = protokoll {
                nimmNeuGelesenes(gefunden, statt: bekannt, letzteAenderungFehlt: letzteAenderungFehlt)
            } else {
                beginneMit(gefunden, letzteAenderungFehlt: letzteAenderungFehlt, lage)
            }
        case .nichtLesbar(let vorlaeufig):
            // Gesperrt: beim naechsten Mal wieder versuchen. Kaputt: Das wird von selbst nicht besser.
            mussLesen = vorlaeufig
            protokoll = vorlaeufig ? protokoll : nil
        }
    }

    /// Zum ersten Mal nach dem App-Start gelesen.
    private func beginneMit(_ gefunden: Protokoll, letzteAenderungFehlt: Bool, _ lage: Lage) {
        var neu = gefunden
        if letzteAenderungFehlt {
            neu.stand += Self.sprung
            neu.merker.aenderungFehlt = lage.jetzt
        }
        pruefeRest(&neu, lage)
        // Bis es auf der Platte ist, gilt zumindest das. Beim Auftrag danach kommt alles mit.
        protokoll = neu
        // Nach einem App-Start rechnet niemand mehr.
        neu = mitZeitzone(neu, lage).ohneHaengende([])
        if neu != gefunden {
            _ = speichere(alsNaechster(neu, lage), lage)
        }
    }

    /// Mitten im Betrieb noch einmal gelesen. Ein frueherer Stand ist aelter als der bestaetigte im Kopf.
    private func nimmNeuGelesenes(_ gefunden: Protokoll, statt bekannt: Protokoll, letzteAenderungFehlt: Bool) {
        guard !letzteAenderungFehlt, gefunden != bekannt else {
            return
        }
        var neu = gefunden
        if neu.stand <= bekannt.stand {
            neu.stand = bekannt.stand + Self.sprung
        }
        protokoll = neu
    }

    private func neuesProtokoll(_ lage: Lage) -> Protokoll? {
        Zeitzonenliste().ergaenzt(zone: lage.zone, jetzt: lage.jetzt.datum).map {
            Protokoll.leer(jetzt: lage.jetzt, zeitzonen: $0)
        }
    }

    // MARK: Schreiben

    private func speichere(_ neu: Protokoll, _ lage: Lage) -> Bool {
        switch ablage.schreibe(neu, jetzt: lage.jetzt) {
        case .gespeichert:
            protokoll = neu
            return true
        case .nichtGespeichert(let grund):
            melde("Protokoll nicht gespeichert: \(Self.wort(grund))")
            guard grund == .ungewiss || grund == .fremderStand else {
                return false
            }
            // Auf der Platte steht vielleicht doch der neue Stand. Es zaehlt, was dort wirklich steht.
            liesProtokoll(lage)
            return protokoll == neu
        }
    }

    /// Fuer das, was der Kern von sich aus schreibt.
    private func alsNaechster(_ neu: Protokoll, _ lage: Lage) -> Protokoll {
        var naechster = neu
        naechster.stand += 1
        naechster.geschrieben = lage.jetzt
        return naechster
    }

    private func mitZeitzone(_ alt: Protokoll, _ lage: Lage) -> Protokoll {
        let damals = gemerkterWechsel.flatMap { $0.zone == lage.zone.identifier ? $0.ab.datum : nil }
        guard let liste = alt.zeitzonen.ergaenzt(zone: lage.zone, jetzt: damals ?? lage.jetzt.datum) else {
            gemerkterWechsel = nil
            return alt
        }
        gemerkterWechsel = liste.staende.last
        var neu = alt
        neu.zeitzonen = liste
        return neu
    }

    // MARK: Zeilen fuers Startprotokoll

    private static func zeile(_ meldung: Dateimeldung) -> String {
        let anfang = "\(meldung.datei) nicht lesbar: \(wort(meldung.grund))"
        return meldung.liegtJetztUnter.map { anfang + ", liegt jetzt unter \($0)" } ?? anfang
    }

    private static func wort(_ grund: Lesegrund) -> String {
        switch grund {
        case .fehlt: return "fehlt"
        case .kaputt: return "kaputt"
        case .keinFormat: return "keine Formatnummer"
        case .neueresFormat(let format): return "neueres Format \(format)"
        case .nichtZuOeffnen(let fehler): return "\(fehler.art.rawValue) (\(fehler.nummer))"
        }
    }

    private static func wort(_ grund: Schreibgrund) -> String {
        switch grund {
        case .nichtGelesen: return "noch nicht gelesen"
        case .nichtDarstellbar: return "nicht darstellbar"
        case .fremderStand: return "anderer Stand auf der Platte"
        case .ungewiss: return "ungewiss"
        case .platte(let fehler): return "\(fehler.art.rawValue) (\(fehler.nummer))"
        }
    }
}

extension Protokoll {
    fileprivate func hatDieselbenWerte(wie anderes: Protokoll) -> Bool {
        werte == anderes.werte && insulin == anderes.insulin && pumpenuhr == anderes.pumpenuhr
    }

    /// Steht irgendwo `rechnet`, und niemand rechnet mehr: Die App war weg, oder die Zahl liess sich nicht speichern.
    /// So ein Eintrag gilt ueberall als `keiner` mit `unklar`, auch wenn es auf der Platte noch anders steht (bruecke.md 5).
    func ohneHaengende(_ rechnungen: Set<UUID>) -> Protokoll {
        var neu = self
        neu.eintraege = eintraege.map { eintrag in
            guard eintrag.jetzt.vergleich == .rechnet, !rechnungen.contains(eintrag.jetzt.id) else {
                return eintrag
            }
            var beendet = eintrag
            beendet.jetzt.vergleich = .keiner
            beendet.jetzt.ohneVergleich = .unklar
            beendet.jetzt.loop = nil
            return beendet
        }
        return neu
    }
}
