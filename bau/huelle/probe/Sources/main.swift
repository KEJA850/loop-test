import Foundation
@testable import Gespielt
@testable import Huelle
import Kern

// Wird nur von probe/*.mjs benutzt: die echte Huelle mit dem echten Kern, dahinter eine Seite in Chrome.
// Je Zeile ein JSON. Herein: was WebKit und iOS melden. Hinaus: was die Huelle von ihnen will.
//   huellenprobe <Ordner fuer die Dateien> [leer|voll|<Tage>]

final class Rohr: @unchecked Sendable {
    private let schloss = NSLock()

    func sage(_ felder: [String: Any]) {
        guard let daten = try? JSONSerialization.data(withJSONObject: felder) else {
            return
        }
        schloss.lock()
        FileHandle.standardOutput.write(daten + Data("\n".utf8))
        schloss.unlock()
    }
}

let rohr = Rohr()

@MainActor
final class Fenster: Seitenflaeche, Iphone {
    private var fertig: [Int: @MainActor (Uebergabe) -> Void] = [:]
    private var kennung = 0
    var istVerdeckt = false
    private var zeiten: Set<Int> = []
    var offen: (@MainActor (Bool) -> Void)?
    var rueckmeldung: (@MainActor (Teilablauf.Rueckmeldung) -> Void)?
    var foto: (@MainActor (Fotowahl) -> Void)?

    func baueSeite(_ nummer: Int) {
        rohr.sage(["baue": nummer])
    }

    func uebergib(_ text: String, _ nummer: Int, fertig: @escaping @MainActor (Uebergabe) -> Void) {
        kennung += 1
        self.fertig[kennung] = fertig
        rohr.sage(["uebergib": text, "nummer": nummer, "kennung": kennung])
    }

    func istUebergeben(_ kennung: Int, _ ergebnis: Uebergabe) {
        fertig.removeValue(forKey: kennung)?(ergebnis)
    }

    func zeigeNotseite() {
        rohr.sage(["notseite": true])
    }

    func setze(_ modus: Standkopf.Modus) {
        rohr.sage(["modus": modus.rawValue])
    }

    func bitte(ablauf: @escaping @MainActor () -> Void) -> Int? {
        kennung += 1
        zeiten.insert(kennung)
        return kennung
    }

    func beende(_ kennung: Int) {
        zeiten.remove(kennung)
    }

    var haelt: Int {
        zeiten.count
    }

    func zeige(
        _ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void,
        rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void
    ) {
        self.rueckmeldung = rueckmeldung
        rohr.sage(["teilen": dateien.map(\.lastPathComponent)])
        offen(true)
    }

    func schliesse() {
        rohr.sage(["teilen": "zu"])
    }

    func oeffneEinstellungen() {
        rohr.sage(["einstellungen": true])
    }

    func waehleFoto(_ fertig: @escaping @MainActor (Fotowahl) -> Void) {
        foto = fertig
        rohr.sage(["fotowahl": true])
    }
}

@MainActor
final class Programm {
    let fenster = Fenster()
    let loop: GespielterLoop
    let welt: GespielteWelt
    let huelle: Apphuelle
    private let stoerer: Stoerer

    init(_ ordner: URL, _ inhalt: String) {
        let platte = EchtePlatte(ordner: ordner)
        try? platte.legeOrdnerAn()
        #if PRUEFBAU
        if let tage = Int(inhalt), let daten = Erfundenes.protokoll(tage: tage, jetzt: Date(), zone: .current) {
            _ = Erfundenes.lege(daten, in: platte)
        }
        Pruefseite.bereiteVor(platte)
        #endif
        let welt = GespielteWelt(verbunden: inhalt != "leer")
        self.welt = welt
        loop = GespielterLoop(platte: platte) { zeile in
            welt.melde(zeile)
        }
        let teilordner = ordner.appendingPathComponent("teilen")
        let dateien = TestDatei(quelle: welt, ordner: teilordner, durchgaenge: Tagesdateien(ordner: ordner), uhr: Echtuhr()) { welt.melde($0) }
        huelle = Apphuelle(
            ordner: ordner, teilordner: teilordner, platte: platte, uhr: .iPhone, loop: loop,
            welt: welt, dateibau: dateien, iphone: fenster,
            huellenuhr: Echtuhr(), seite: { _ in nil })
        stoerer = Stoerer(huelle) { welt.gib(.zahl($0), pfeil: "→") }
        huelle.lauf.flaeche = fenster
        welt.beiZucker = { [weak huelle] in huelle?.meldeZucker() }
        welt.beiEreignis = { [weak huelle] in huelle?.melde($0) }
    }

    func tue(_ b: [String: Any]) {
        let zahl = b["zahl"] as? Int ?? 0
        switch b["tu"] as? String {
        case "seite":
            huelle.lauf.nimm(b["text"] as? String ?? "", von: b["nummer"] as? Int ?? 0)
        case "uebergeben":
            let wie = b["wie"] as? String
            fenster.istUebergeben(b["kennung"] as? Int ?? 0, wie == nil ? .angekommen : wie == "weg" ? .seiteWeg : .fehler(wie ?? ""))
        case "starte": huelle.starte(.vorne)
        case "hinten":
            huelle.wirdInaktiv()
            huelle.gehtNachHinten()
        case "vorne":
            NSTimeZone.resetSystemTimeZone()
            huelle.kommtNachVorne()
            huelle.wirdAktiv(lebt: true)
        case "abgestuerzt": huelle.lauf.istAbgestuerzt(b["nummer"] as? Int ?? 0)
        case "wirfweg": huelle.lauf.wirfSeiteWeg()
        case "nochmal": huelle.versucheNochmal()
        case "sende": huelle.sendeDateien()
        case "geteilt":
            fenster.rueckmeldung?(.init(ziel: b["ziel"] as? String, fertig: b["fertig"] as? Bool ?? true, fehler: false, menueNochDa: false))
        case "foto": fenster.foto?(.bild(Data([0xFF, 0xD8, 0xFF, 0xD9])))
        case "zucker": welt.gib(.zahl(zahl), pfeil: b["pfeil"] as? String)
        case "stoere": stoerer.beginne()
        case "tief": welt.gib(.tief, pfeil: nil)
        case "altere": welt.altere(um: Double(zahl))
        #if PRUEFBAU
        case "scheitert": huelle.pruefschalter.platte.scheitertNoch = zahl
        case "verzoegert": huelle.pruefschalter.verzoegerung = Double(zahl)
        case "verschlucke": huelle.pruefschalter.verschluckeAntworten = zahl
        case "zeichnenScheitert": huelle.pruefschalter.zeichnenScheitert = zahl
        case "stumm": huelle.pruefschalter.stummNachRueckkehr = true
        case "waechter": huelle.pruefschalter.waechterGreift = zahl
        case "dateiScheitert": huelle.pruefschalter.dateiScheitert = zahl
        case "sucheEndetHinten": huelle.pruefschalter.sucheEndetHinten = true
        case "beimStart": Merkzettelblock().setze(zahl, b["was"] as? String ?? "")
        case "veraltet": huelle.pruefschalter.veraltet = zahl
        case "beende":
            huelle.pruefschalter.platte.beendeBei(Plattenschalter.Ende(rawValue: zahl) ?? .nie, nach: b["davor"] as? Int ?? 0)
        #endif
        case "wie":
            let m = huelle.lauf.messung
            rohr.sage([
                "wie": "\(huelle.lauf.zustand)", "haelt": fenster.haelt, "vorDerDosis": loop.vorDerDosis.count, "rechnungen": loop.rechnungen,
                "zeilen": welt.zeilen, "gebaut": m.gebauteSeiten, "bisLaden": m.bisLaden ?? -1, "bisBild": m.bisBild ?? -1,
                "letztesBild": m.letztesBild ?? -1, "laengstesBild": m.laengstesBild, "stand": m.groessterStand,
                "notseite": huelle.notseite.meldung.text,
            ])
        default: rohr.sage(["unbekannt": b["tu"] as? String ?? ""])
        }
    }
}

setvbuf(stdout, nil, _IOLBF, 0)
let ordner = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let programm = MainActor.assumeIsolated { Programm(ordner, CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "voll") }
Thread.detachNewThread {
    while let zeile = readLine() {
        let befehl = (try? JSONSerialization.jsonObject(with: Data(zeile.utf8))) as? [String: Any]
        nonisolated(unsafe) let felder = befehl ?? [:]
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                programm.tue(felder)
            }
        }
    }
    exit(0)
}
rohr.sage(["bereit": true])
dispatchMain()
