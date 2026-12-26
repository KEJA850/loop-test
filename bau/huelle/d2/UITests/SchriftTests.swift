import XCTest

/// Passt alles auf das kleinste iPhone, auch in der groessten Schrift? Nur hier rechnet Apples eigene Schrift, am PC ist es eine andere.
///
/// Je Bildschirm ein Bild und eine Messung in der Seite selbst (App/Drehbuch.js): Kein Text ist breiter als sein Feld,
/// jeder Knopf ist erreichbar. Im Protokoll steht zu jeder Messung eine Zeile mit `D2-SCHRIFT`.
/// Die Schriftgroesse stellt der Ablauf am Simulator ein (github/lauf-d2.yml) und nennt sie in `D2_SCHRIFT`.
@MainActor
final class SchriftTests: Simulatorfall {
    private struct Messung: Decodable {
        struct Flaeche: Decodable {
            let breite: Double
            let hoehe: Double
            /// Der Bildschirm, wie er ist. Sonst nachgestellt, in derselben Schrift.
            let geraet: Bool
            let anzahl: Int
            let maengel: [String]
        }

        let name: String
        let schrift: Double
        let messungen: [Flaeche]
    }

    override func setUp() async throws {
        // Ein Mangel soll die naechste Messung nicht verhindern.
        continueAfterFailure = true
    }

    private func messe(_ name: String, neu: String? = nil, drehbuch: String) throws {
        let verlangt = ProcessInfo.processInfo.environment["D2_SCHRIFT"].flatMap(Double.init)
        starte(neu: neu, drehbuch: drehbuch, ["D2_OHNE_STREIFEN": "1"])
        let stand = try bisFertig()
        bild("schrift-\(verlangt.map { "\(Int($0))" } ?? "x")-\(name)")
        let messungen = try stand.messungen.map { try JSONDecoder().decode(Messung.self, from: Data($0.utf8)) }
        XCTAssertEqual(messungen.count, drehbuch.components(separatedBy: "messen:").count - 1, "Messungen")
        for messung in messungen {
            if let verlangt {
                XCTAssertEqual(messung.schrift.rounded(), verlangt, "Die Schrift am Simulator ist nicht eingestellt")
            }
            for flaeche in messung.messungen {
                let wo = "\(Int(flaeche.breite)) x \(Int(flaeche.hoehe))\(flaeche.geraet ? "" : " nachgestellt"), Schrift \(Int(messung.schrift.rounded())), \(messung.name)"
                let was = flaeche.anzahl == 0 ? "gut" : "\(flaeche.anzahl) MAENGEL: " + flaeche.maengel.joined(separator: " | ")
                print("D2-SCHRIFT \(wo): \(was)")
                XCTAssertEqual(flaeche.anzahl, 0, "\(wo): \(was)")
            }
        }
    }

    func test01Heute() throws {
        try messe("heute", neu: "4", drehbuch: "tab=heute;messen:Heute")
    }

    func test02Verlauf() throws {
        try messe("verlauf", neu: "4", drehbuch: "tab=verlauf;messen:Verlauf")
    }

    func test03Daten() throws {
        try messe("daten", neu: "4", drehbuch: "tab=daten;messen:Daten")
    }

    func test04Einstellungen() throws {
        try messe("einstellungen", neu: "4", drehbuch: "tab=einstellungen;messen:Einstellungen")
    }

    func test05DeineWerte() throws {
        try messe("deine-werte", neu: "4", drehbuch: "tab=einstellungen;werteblatt;messen:Deine Werte")
    }

    func test06Eintragen() throws {
        try messe("eintragen", neu: "4", drehbuch: "eintragen;messen:Eintragen leer;taste=4;taste=5;feld=dosis;taste=4;verz;messen:Eintragen, Teil verzögert;verz;feld=dosis;messen:Eintragen")
    }

    func test07Vergleich() throws {
        try messe("vergleich", neu: "4", drehbuch: "eintragen;taste=4;taste=5;feld=dosis;taste=4;fragen;text:schon abgegeben?;messen:Rückfrage;ja;text:Loops Vorschlag;messen:Vergleich")
    }

    func test08Einrichtung() throws {
        try messe("einrichtung-1", neu: "leer", drehbuch: "text:Willkommen;messen:Einrichtung 1")
        try messe("einrichtung-2", neu: "leer", drehbuch: "text:Willkommen;schritt;insulin=Lyumjev;messen:Einrichtung 2")
        // Dieselben Werte wie bei „Deine Werte“, denn der Korrekturbereich ist die laengste Zeile.
        try messe("einrichtung-3", neu: "leer", drehbuch: "text:Willkommen;schritt;insulin=Lyumjev;schritt;messen:Einrichtung 3 leer;wert=Basalrate;taste=1;messen:Basalrate;wertspeichern;wert=Kohlenhydrate zu Insulin;taste=1;taste=0;wertspeichern;wert=Korrekturfaktor;taste=4;taste=5;wertspeichern;wert=Korrekturbereich;taste=1;taste=0;taste=0;feld=1;taste=1;taste=1;taste=0;messen:Korrekturbereich;wertspeichern;wert=Sicherheitsgrenze;taste=8;taste=0;wertspeichern;wert=Maximaler Bolus;taste=1;taste=0;wertspeichern;wert=Maximale Basalrate;taste=3;wertspeichern;pumpenuhrblatt;pumpenuhr=ja;messen:Einrichtung 3")
        // Ohne „neu“: Es geht dort weiter, wo sie war.
        try messe("einrichtung-4", drehbuch: "text:Deine Werte;schritt;messen:Einrichtung 4")
    }
}
