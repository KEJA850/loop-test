import Foundation

/// Warum der Stand gerade kommt (bruecke.md 4.2).
public enum Anlass: String, Encodable, Sendable {
    case laden
    case antwort
    case rueckkehr
    case zucker
    case minute
    case mitternacht
    case zeitzone
    case zahl
    case ereignis
    case eigene
}

/// Das Ende von etwas Langem. Kommt es im Hintergrund, hebt die Huelle es bis nach der Rueckkehr auf.
public enum Ereignis: Equatable, Sendable {
    public enum Teilen: Equatable, Sendable {
        case menueOffen
        /// Nur AirDrop und Nachrichten zaehlen als gesendet.
        case gesendet(mit: Ziel, ausEnde: Bool)
        case nurGesichert
        case anderesZiel
        case abgebrochen
        case kaputt
    }

    public enum Ziel: String, Sendable {
        case airDrop = "AirDrop"
        case nachrichten = "Nachrichten"
    }

    case teilen(Teilen)
    /// Das neue Bild liegt schon unter dieser Kennung da.
    case fotoDa(UUID)
    case fotoAbgebrochen
    case fotoGehtNicht
    /// Der erste neue Wert nach dem Beginn der Suche. `erst`: beim ersten Einrichten.
    case sensorVerbunden(erst: Bool)
    case sensorNichtGefunden(erst: Bool)

    fileprivate var json: JSONWert {
        switch self {
        case .teilen(let ergebnis):
            return Self.teilen(ergebnis)
        case .fotoDa:
            return .felder(["art": .text("foto"), "ergebnis": .text("da")])
        case .fotoAbgebrochen:
            return .felder(["art": .text("foto"), "ergebnis": .text("abgebrochen")])
        case .fotoGehtNicht:
            return .felder(["art": .text("foto"), "ergebnis": .text("geht_nicht")])
        case .sensorVerbunden(let erst):
            return .felder(["art": .text("sensor"), "ergebnis": .text("verbunden"), "erst": .wahrheit(erst)])
        case .sensorNichtGefunden(let erst):
            return .felder(["art": .text("sensor"), "ergebnis": .text("nicht_gefunden"), "erst": .wahrheit(erst)])
        }
    }

    private static func teilen(_ ergebnis: Teilen) -> JSONWert {
        var mit = JSONWert.null
        let wort: String
        switch ergebnis {
        case .menueOffen:
            wort = "menue_offen"
        case .gesendet(let ziel, _):
            wort = "gesendet"
            mit = .text(ziel.rawValue)
        case .nurGesichert:
            wort = "nur_gesichert"
        case .anderesZiel:
            wort = "anderes_ziel"
        case .abgebrochen:
            wort = "abgebrochen"
        case .kaputt:
            wort = "kaputt"
        }
        return .felder(["art": .text("teilen"), "ergebnis": .text(wort), "mit": mit])
    }
}

/// Ein Feld, das immer dasteht, leer als `null`. Wie `OderNull`, nur zum Schreiben.
@propertyWrapper
struct ImmerDa<Inhalt: Encodable>: Encodable {
    var wrappedValue: Inhalt?

    init(wrappedValue: Inhalt?) {
        self.wrappedValue = wrappedValue
    }

    func encode(to encoder: Encoder) throws {
        var behaelter = encoder.singleValueContainer()
        if let wrappedValue {
            try behaelter.encode(wrappedValue)
        } else {
            try behaelter.encodeNil()
        }
    }
}

/// Die eine Nachricht vom Kern an die Seite. Jeder Name hier ist ein Feld aus bruecke.md 4.1.
struct Nachricht: Encodable {
    enum Zustand: String, Encodable {
        case bereit
        case einrichtung
        case unlesbar
    }

    struct Uhrfeld: Encodable {
        let jetzt: Zeitpunkt
        let heute: Tag
        let zonen: [Zonenzeile]
    }

    struct App: Encodable {
        let fassung: String
        let laeuftAb: Tag
    }

    struct Zuckerfeld: Encodable {
        let zustand: String
        @ImmerDa var wert: Int? = nil
        @ImmerDa var pfeil: String? = nil
        @ImmerDa var wort: String? = nil
        @ImmerDa var zeit: Zeitpunkt? = nil
        @ImmerDa var letzter: Letzter? = nil
    }

    struct Letzter: Encodable {
        let art: String
        @ImmerDa var wert: Int? = nil
        let zeit: Zeitpunkt
    }

    /// In der Nachricht eine Liste mit zwei Stellen.
    struct Kurvenpunkt: Encodable {
        let zeit: Zeitpunkt
        let wert: Int

        func encode(to encoder: Encoder) throws {
            var liste = encoder.unkeyedContainer()
            try liste.encode(zeit)
            try liste.encode(wert)
        }
    }

    struct Sensor: Encodable {
        let verbunden: Bool
        let suche: Bool
        let nichtGefunden: Bool
        @ImmerDa var ersterWertGegen: Zeitpunkt? = nil
    }

    struct Wirkt: Encodable {
        let um: Zeitpunkt
        let insulin: Double
        let essen: Double
        let insulinKurve: [Double]
        let essenKurve: [Double]
    }

    struct Daten: Encodable {
        struct Neu: Encodable {
            let alles: Bool
            let eintraege: Int
            let notizen: Int
            let sonst: Bool
        }

        @ImmerDa var zuletztGesendet: Zeitpunkt? = nil
        let neuSeitdem: Neu
        let testEnde: Int
        let tageImTest: Int
        let zuckerwerte: Int
    }

    struct Sicherungsfeld: Encodable {
        let folge: Int
        @ImmerDa var inhalt: [String: JSONWert]? = nil
        let erledigt: [String]
    }

    struct Antwortfeld: Encodable {
        let nummer: UUID
        let auftrag: String
        let ok: Bool
        let schonGebucht: Bool
        let geschrieben: Bool
        @ImmerDa var grund: Ablehnungsgrund? = nil
        @ImmerDa var was: String? = nil
        @ImmerDa var id: UUID? = nil
    }

    let bruecke = 1
    let laufend: Int
    let anlass: Anlass
    @ImmerDa var antwort: Antwortfeld? = nil
    @ImmerDa var ereignis: JSONWert? = nil
    let zustand: Zustand
    @ImmerDa var stand: Int? = nil
    let uhr: Uhrfeld
    let app: App
    @ImmerDa var testBeginn: Zeitpunkt? = nil
    @ImmerDa var protokoll: Protokollfeld? = nil
    @ImmerDa var einrichtung: Einrichtung? = nil
    let lagen: [String]
    @ImmerDa var hinweis: String? = nil
    @ImmerDa var zucker: Zuckerfeld? = nil
    @ImmerDa var kurve: [Kurvenpunkt]? = nil
    @ImmerDa var sensor: Sensor? = nil
    @ImmerDa var wirkt: Wirkt? = nil
    @ImmerDa var daten: Daten? = nil
    @ImmerDa var eigenes: Eigenes? = nil
    let sicherung: Sicherungsfeld
}

extension Nachricht.Antwortfeld {
    init?(_ antwort: Antwort) {
        guard let nummer = antwort.nummer else {
            return nil
        }
        self.init(
            nummer: nummer,
            auftrag: antwort.auftrag.isEmpty ? "?" : antwort.auftrag,
            ok: antwort.ok,
            schonGebucht: antwort.schonGebucht,
            geschrieben: antwort.geschrieben,
            grund: antwort.grund,
            was: antwort.was.flatMap { $0.isEmpty ? nil : String($0.prefix(200)) },
            id: antwort.id
        )
    }
}

extension Ereignis {
    var alsFeld: JSONWert {
        json
    }
}

// MARK: Das Protokoll, so wie die Seite es bekommt

/// Nur Ungeloeschtes, in der Reihenfolge des Eintragens. Listen, die nie kuerzer werden duerfen, bekommt die Seite
/// gar nicht, dann kann sie sie auch nicht kuerzer machen.
struct Protokollfeld: Encodable {
    struct Zeile: Encodable {
        struct Loop: Encodable {
            let ie: Double
            let begrenzt: Bool
            @ImmerDa var nullGrund: NullGrund? = nil
            @ImmerDa var fingertestId: UUID? = nil
        }

        let id: UUID
        let art: Eintragsart
        let zeit: Zeitpunkt
        let eingabe: Zeitpunkt
        @ImmerDa var gramm: Int? = nil
        @ImmerDa var tempo: Tempo? = nil
        @ImmerDa var essenAbstand: Int? = nil
        let gegenUnterzucker: Bool
        @ImmerDa var dosis: Double? = nil
        @ImmerDa var womit: Womit? = nil
        @ImmerDa var verzoegert: Verzoegert? = nil
        @ImmerDa var vergleich: Vergleichszustand? = nil
        @ImmerDa var loop: Loop? = nil
        @ImmerDa var ohneVergleich: OhneVergleich? = nil
        @ImmerDa var note: Note? = nil
        let alteStaende: Int
        /// Fuer diese Uhrzeit galt Loops Zahl.
        let vergleichZeit: Zeitpunkt
    }

    struct Pumpe: Encodable {
        let id: UUID
        let art: Pumpenart
        let beginn: Zeitpunkt
        @ImmerDa var ende: Zeitpunkt? = nil
        @ImmerDa var endeEingabe: Zeitpunkt? = nil
        @ImmerDa var geplant: Zeitpunkt? = nil
        @ImmerDa var rate: Double? = nil
        @ImmerDa var prozent: Int? = nil
        let eingabe: Zeitpunkt
    }

    struct Test: Encodable {
        let id: UUID
        let zeit: Zeitpunkt
        let wert: Int
        let eingabe: Zeitpunkt
    }

    struct Umstandszeile: Encodable {
        let id: UUID
        let art: Umstandsart
        let beginn: Zeitpunkt
        @ImmerDa var ende: Zeitpunkt? = nil
        let eingabe: Zeitpunkt
    }

    struct Notizzeile: Encodable {
        let id: UUID
        let zeit: Zeitpunkt
        let seite: String
        let text: String
        let zucker: String
        @ImmerDa var umstand: UUID? = nil
        let gesendet: Notizstand
    }

    let eintraege: [Zeile]
    let pumpe: [Pumpe]
    let fingertests: [Test]
    let werte: [Wertstand]
    let insulin: [Insulinstand]
    let pumpenuhr: [Pumpenuhrstand]
    let umstaende: [Umstandszeile]
    let notizen: [Notizzeile]
    let tage: [Tag]
}

extension Protokollfeld {
    /// - Parameter p: schon ohne haengende Rechnungen.
    init(_ p: Protokoll, notizstand: (UUID) -> Notizstand) {
        eintraege = p.eintraege.filter { $0.jetzt.geloescht == nil }.map(Zeile.init)
        pumpe = p.pumpe.filter { $0.geloescht == nil }.map { zeile in
            Pumpe(
                id: zeile.id, art: zeile.art, beginn: zeile.beginn, ende: zeile.ende, endeEingabe: zeile.endeEingabe,
                geplant: zeile.geplant, rate: zeile.rate, prozent: zeile.prozent, eingabe: zeile.eingabe
            )
        }
        fingertests = p.fingertests.filter { $0.geloescht == nil }.map { zeile in
            Test(id: zeile.id, zeit: zeile.zeit, wert: zeile.wert, eingabe: zeile.eingabe)
        }
        werte = p.werte
        insulin = p.insulin
        pumpenuhr = p.pumpenuhr
        umstaende = p.umstaende.filter { $0.geloescht == nil }.map { zeile in
            Umstandszeile(id: zeile.id, art: zeile.art, beginn: zeile.beginn, ende: zeile.ende, eingabe: zeile.eingabe)
        }
        notizen = p.notizen.filter { $0.geloescht == nil }.map { zeile in
            Notizzeile(
                id: zeile.id, zeit: zeile.zeit, seite: zeile.seite, text: zeile.text, zucker: zeile.zucker,
                umstand: zeile.umstand, gesendet: notizstand(zeile.id)
            )
        }
        tage = p.tage.map(\.datum)
    }
}

extension Protokollfeld.Zeile {
    init(_ eintrag: Eintrag) {
        let jetzt = eintrag.jetzt
        self.init(
            id: jetzt.id,
            art: jetzt.art,
            zeit: jetzt.zeit,
            eingabe: jetzt.eingabe,
            gramm: jetzt.gramm,
            tempo: jetzt.tempo,
            essenAbstand: jetzt.essenAbstand,
            gegenUnterzucker: jetzt.gegenUnterzucker,
            dosis: jetzt.dosis,
            womit: jetzt.womit,
            verzoegert: jetzt.verzoegert,
            vergleich: jetzt.vergleich,
            loop: jetzt.loop.map {
                Loop(ie: $0.ie, begrenzt: $0.begrenzt, nullGrund: $0.nullGrund, fingertestId: $0.fingertestId)
            },
            // Solange Loop rechnet, waere auch der Grund schon ein Hinweis (bruecke.md 4.4).
            ohneVergleich: jetzt.vergleich == .rechnet ? nil : jetzt.ohneVergleich,
            note: jetzt.vergleich == .da ? jetzt.bewertungen.last?.note : nil,
            alteStaende: eintrag.frueher.count,
            vergleichZeit: eintrag.vergleichZeit
        )
    }
}
