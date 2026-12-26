import Foundation
@testable import Kern

// Prüfung 8 (T6a, Vertrag 8): rechnet die Lagen aus seite.mjs mit dem Kern nach. Sagt er etwas anderes als die Seite, ist es rot.
// Aufruf: Vergleich <Datei mit den Lagen>
//
// Zwei Namen erwartet dieses Programm in Mitlauf/Gemeinsam/Anzeige (T18a, T24). Heißen sie dort anders, dann hier ändern:
//     enum Zuckeranzeige {
//         static func wort(mgdl: Int) -> String              // "tief", "hoch" oder ""
//         static func zeigtZahl(nachMinuten: Int) -> Bool    // sonst steht „– –“ da
//     }

struct Regelname: Decodable {
    let regel: String
    let jetzt: Int?
}

struct Falsch: Error {
    let text: String
}

func zeit(_ tausendstel: Int, _ abstand: Int = 60) throws -> Zeitpunkt {
    guard let abstand = Abstand(sekunden: abstand * 60), let zeit = Zeitpunkt(tausendstel: tausendstel, abstand: abstand) else {
        throw Falsch(text: "keine Zeit: \(tausendstel)")
    }
    return zeit
}

func kennung(_ nummer: Int) throws -> UUID {
    guard let id = UUID(uuidString: "00000000-0000-4000-8000-" + String(format: "%012d", nummer)) else {
        throw Falsch(text: "keine Kennung: \(nummer)")
    }
    return id
}

func gleich<T: Equatable>(_ was: String, seite: T, kern: T) throws {
    guard seite == kern else {
        throw Falsch(text: "\(was): Seite \(seite), Kern \(kern)")
    }
}

// MARK: Trägt der Vergleich nach einer Änderung noch?

struct Passt: Decodable {
    struct Alt: Decodable {
        let zeit: Int
        let zuerst: Int?
        let dosis: Double
        let gramm: Int?
        let tempo: Tempo
        let essen: Int
    }

    struct Neu: Decodable {
        let art: Eintragsart
        let zeit: Int
        let dosis: Double?
        let gramm: Int?
        let tempo: Tempo
        let essen: Int
        let verzoegert: Bool
    }

    let alt: Alt
    let neu: Neu
    let soll: Bool

    func stand(_ um: Int, art: Eintragsart, gramm: Int?, tempo: Tempo, essen: Int, dosis: Double?, verzoegert: Bool, vergleich: Vergleichszustand) throws -> Eintragsstand {
        Eintragsstand(
            id: try kennung(1), art: art, zeit: try zeit(um), eingabe: try zeit(um), gramm: gramm,
            essenZeit: gramm == nil ? nil : try zeit(um + essen * 60_000), tempo: gramm == nil ? nil : tempo, gegenUnterzucker: false,
            dosis: dosis, womit: dosis == nil ? nil : .pumpe,
            verzoegert: verzoegert ? Verzoegert(spaeter: 1, dauerH: 2, abgebrochen: nil, geplant: nil) : nil,
            vergleich: vergleich, loop: nil, ohneVergleich: nil, loopFehler: nil, bewertungen: [], geloescht: nil)
    }

    func pruefe() throws {
        let art: Eintragsart = alt.gramm == nil ? .korrektur : .mahlzeit
        let jetziger = try stand(alt.zeit, art: art, gramm: alt.gramm, tempo: alt.tempo, essen: alt.essen, dosis: alt.dosis, verzoegert: false, vergleich: .da)
        var frueher: [FruehererStand] = []
        if let zuerst = alt.zuerst {
            var erster = jetziger
            erster.zeit = try zeit(zuerst)
            frueher = [FruehererStand(bis: try zeit(alt.zeit), stand: erster)]
        }
        let neuer = try stand(neu.zeit, art: neu.art, gramm: neu.gramm, tempo: neu.tempo, essen: neu.essen, dosis: neu.dosis, verzoegert: neu.verzoegert, vergleich: .da)
        try gleich("passtNichtMehr", seite: soll, kern: Vergleichsregeln.passtNichtMehr(Eintrag(jetzt: jetziger, frueher: frueher), neuer))
    }
}

// MARK: Neuer Stand eines Werts

struct Stand: Decodable {
    struct Schritt: Decodable {
        let wert: Int
        let ab: Int
    }

    let beginn: Int
    let wert: Int
    let schritte: [Schritt]
    let fragen: [Int]
    let soll: [Int]
    let staende: Int
    let abstand: Int

    func pruefe() throws {
        let start = try zeit(beginn, abstand)
        var liste = [Pumpenuhrstand(abstand: wert, ab: start, eingabe: start, nur: false)]
        for schritt in schritte {
            liste = Staende.neu(liste, wert: schritt.wert, ab: try zeit(schritt.ab, abstand), eingabe: start)
        }
        try gleich("neuerStand, Zahl der Stände", seite: staende, kern: liste.count)
        let galt = try fragen.map { Staende.gilt(liste, um: try zeit($0, abstand))?.abstand ?? -1 }
        try gleich("neuerStand, was wann galt", seite: soll, kern: galt)
    }
}

// MARK: Ende, Ablösen und Überschneiden an der Pumpe

struct Pumpe: Decodable {
    struct Zeile: Decodable {
        let nr: Int
        let pause: Bool
        let beginn: Int
        let ende: Int?
        let selbst: Bool
    }

    struct Neu: Decodable {
        let pause: Bool
        let beginn: Int
        let dauer: Double
    }

    struct Soll: Decodable {
        let enden: [Int?]
        let loest: Int?
        let stoert: Bool
    }

    let jetzt: Int
    let liste: [Zeile]
    let neu: Neu
    let soll: Soll
    /// Alle Zeiten liegen auf vollen 10 Minuten. Dann müssen beide genau dasselbe sagen.
    let grob: Bool

    func pruefe() throws {
        let um = try zeit(jetzt)
        guard let zone = TimeZone(identifier: "Europe/Zurich"), let zonen = Zeitzonenliste().ergaenzt(zone: zone, jetzt: um.datum) else {
            throw Falsch(text: "keine Zeitzone")
        }
        var p = Protokoll.leer(jetzt: um, zeitzonen: zonen)
        p.pumpe = try liste.map { zeile in
            let ende = try zeile.ende.map { try zeit($0) }
            return Pumpenaenderung(
                id: try kennung(zeile.nr), art: zeile.pause ? .pausiert : .weniger, beginn: try zeit(zeile.beginn), ende: ende,
                endeEingabe: zeile.selbst ? um : nil, geplant: zeile.pause ? nil : ende, rate: zeile.pause ? nil : 0.5, prozent: nil, eingabe: um, geloescht: nil)
        }
        try gleich("ende", seite: soll.enden, kern: p.pumpe.map { p.ende(von: $0)?.tausendstel })
        let beginn = try zeit(neu.beginn)
        try gleich("loestAb", seite: try soll.loest.map { try kennung($0) }, kern: p.loestAb(um: beginn, jetzt: um)?.id)
        let auftrag = PumpeAnlegen(id: try kennung(99), art: neu.pause ? .pausiert : .weniger, beginn: beginn, dauerH: neu.pause ? nil : neu.dauer, rate: neu.pause ? nil : 0.5, prozent: nil)
        var stoert = false
        do throws(Ablehnung) {
            _ = try auftrag.wende(auf: &p, lage: Lage(jetzt: um, zone: zone))
        } catch {
            guard error.grund == .ueberschneidet else {
                throw Falsch(text: "pumpe_anlegen abgelehnt: \(error)")
            }
            stoert = true
        }
        // Zwischen 4 und 5 Minuten darf die Seite strenger sein (Vertrag 2.1). Der Kern nie: Sonst lehnt er ab, was die Seite eben angekündigt hat
        if grob || stoert {
            try gleich("Überschneiden", seite: soll.stoert, kern: stoert)
        }
    }
}

// MARK: In welcher Zeitzone eine Zeit liegt, die aus einer anderen entsteht

struct Zone: Decodable {
    let jetzt: Int
    /// Zuerst die jetzige, dann die uebrigen, die juengste zuerst.
    let zonen: [String]
    let von: Int
    let abstand: Int
    let dauer: Int
    let soll: Int

    func pruefe() throws {
        let um = try zeit(jetzt, 0)
        var liste = Zeitzonenliste()
        for name in zonen.reversed() {
            guard let zone = TimeZone(identifier: name), let neu = liste.ergaenzt(zone: zone, jetzt: um.datum) else {
                throw Falsch(text: "Zeitzone \(name) unbekannt")
            }
            liste = neu
        }
        guard let jetzige = TimeZone(identifier: zonen[0]) else {
            throw Falsch(text: "keine Zeitzone")
        }
        var lage = Lage(jetzt: um, zone: jetzige)
        lage.zeitzonen = liste
        let neu = lage.abgeleitet(von: try zeit(von, abstand), plus: .minuten(dauer))
        try gleich("Abstand der abgeleiteten Zeit", seite: soll, kern: neu.map { $0.abstand.sekunden / 60 } ?? -1)
    }
}

// MARK: Welche Vergleiche mit einem Fingertest wegfallen

struct Finger: Decodable {
    struct Zeile: Decodable {
        let nr: Int
        let finger: Int?
        let da: Bool
    }

    let jetzt: Int
    let eintraege: [Zeile]
    let soll: [Int]

    func pruefe() throws {
        let um = try zeit(jetzt)
        guard let zone = TimeZone(identifier: "Europe/Zurich"), let zonen = Zeitzonenliste().ergaenzt(zone: zone, jetzt: um.datum) else {
            throw Falsch(text: "keine Zeitzone")
        }
        var p = Protokoll.leer(jetzt: um, zeitzonen: zonen)
        p.fingertests = try [101, 102].map { Fingertest(id: try kennung($0), zeit: um, wert: 122, eingabe: um, geloescht: nil) }
        p.eintraege = try eintraege.map { zeile in
            let zahl = Loopzahl(
                ie: 3, ieGenau: 3, begrenzt: false, nullGrund: nil, berechnet: um, zucker: 122, zuckerZeit: nil, insulinAktiv: 0, essenAktiv: 0,
                fingertest: nil, fingertestId: try zeile.finger.map { try kennung($0) })
            return Eintrag(
                jetzt: Eintragsstand(
                    id: try kennung(zeile.nr), art: .korrektur, zeit: try zeit(jetzt - zeile.nr * 60_000), eingabe: um, gramm: nil, essenZeit: nil, tempo: nil,
                    gegenUnterzucker: false, dosis: 2, womit: .pumpe, verzoegert: nil, vergleich: zeile.da ? .da : .keiner, loop: zeile.da ? zahl : nil,
                    ohneVergleich: zeile.da ? nil : .nachtrag, loopFehler: nil, bewertungen: [], geloescht: nil),
                frueher: [])
        }
        let auftrag = FingertestLoeschen(id: try kennung(101), angekuendigt: .init(vergleichWeg: try soll.map { try kennung($0) }))
        do throws(Ablehnung) {
            _ = try auftrag.wende(auf: &p, lage: Lage(jetzt: um, zone: zone))
        } catch {
            throw Falsch(text: "Fingertest gelöscht: Die Seite kündigt \(soll) an, der Kern lehnt ab: \(error)")
        }
        let weg = try soll.map { try kennung($0) }
        try gleich("Vergleiche ohne Fingertest", seite: weg, kern: p.eintraege.filter { $0.jetzt.ohneVergleich == .finger }.map(\.jetzt.id))
    }
}

// MARK: „tief“, „hoch“ und „– –“

struct Anzeige: Decodable {
    struct Soll: Decodable {
        let zahl: Bool
        let wort: String
    }

    let wert: Int
    let alter: Int
    let soll: Soll

    func pruefe() throws {
        let zahl = Zuckeranzeige.zeigtZahl(nachMinuten: alter)
        try gleich("„– –“ bei \(wert) nach \(alter) Minuten, Zahl zu sehen", seite: soll.zahl, kern: zahl)
        try gleich("Wort bei \(wert) nach \(alter) Minuten", seite: soll.wort, kern: zahl ? Zuckeranzeige.wort(mgdl: wert) : "")
    }
}

// MARK: Alle Zeilen

let leser = JSONDecoder()
let datei = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
var gezaehlt: [String: Int] = [:]
var falsch: [String: [String]] = [:]
for zeile in datei.split(separator: "\n") {
    let daten = Data(zeile.utf8)
    let regel = try leser.decode(Regelname.self, from: daten).regel
    gezaehlt[regel, default: 0] += 1
    do {
        switch regel {
        case "passt": try leser.decode(Passt.self, from: daten).pruefe()
        case "stand": try leser.decode(Stand.self, from: daten).pruefe()
        case "pumpe": try leser.decode(Pumpe.self, from: daten).pruefe()
        case "zone": try leser.decode(Zone.self, from: daten).pruefe()
        case "finger": try leser.decode(Finger.self, from: daten).pruefe()
        case "anzeige": try leser.decode(Anzeige.self, from: daten).pruefe()
        default: throw Falsch(text: "unbekannte Regel")
        }
    } catch {
        // Auch eine Lage, die sich nicht lesen laesst, ist rot. Nichts faellt still weg
        falsch[regel, default: []].append(((error as? Falsch)?.text ?? "\(error)") + "\n      " + zeile.prefix(400))
    }
}
for (regel, texte) in falsch.sorted(by: { $0.key < $1.key }) {
    print("::error::Seite und Kern sind sich nicht einig, \(regel): \(texte.count) von \(gezaehlt[regel] ?? 0) Lagen. Zum Beispiel:")
    texte.prefix(3).forEach { print("   " + $0) }
}
let fehlt = ["passt", "stand", "pumpe", "zone", "finger", "anzeige"].filter { gezaehlt[$0] == nil }
if !fehlt.isEmpty {
    print("::error::Zu diesen Regeln kam keine einzige Lage: \(fehlt.joined(separator: ", "))")
}
guard falsch.isEmpty, fehlt.isEmpty else {
    exit(1)
}
print("Seite und Kern gleich: " + gezaehlt.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", "))
