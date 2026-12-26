#if canImport(CoreGraphics)
// Auf Linux steckt CGRect in Foundation, bei Apple nur der Name davon.
import CoreGraphics
#endif
import Foundation
import Kern
import Testing
@testable import Huelle

@MainActor
private final class SpielBau: Dateibau {
    var fertig: (@MainActor ([URL]?) -> Void)?
    var abgebrochen = 0

    func baue(_ fertig: @escaping @MainActor ([URL]?) -> Void) {
        self.fertig = fertig
    }

    func brichAb() {
        abgebrochen += 1
    }
}

@MainActor
private final class SpielMenue: Teilmenue {
    var gezeigt: [[URL]] = []
    var offen: (@MainActor (Bool) -> Void)?
    var rueckmeldung: (@MainActor (Teilablauf.Rueckmeldung) -> Void)?
    var geschlossen = 0

    func zeige(
        _ dateien: [URL], offen: @escaping @MainActor (Bool) -> Void,
        rueckmeldung: @escaping @MainActor (Teilablauf.Rueckmeldung) -> Void
    ) {
        gezeigt.append(dateien)
        self.offen = offen
        self.rueckmeldung = rueckmeldung
    }

    func schliesse() {
        geschlossen += 1
    }
}

@MainActor
struct TeilablaufTests {
    private let bau = SpielBau()
    private let menue = SpielMenue()
    private let post = Post()
    private let ablauf: Teilablauf
    private let dateien = [URL(fileURLWithPath: "/tmp/loop-test.json"), URL(fileURLWithPath: "/tmp/notizen.txt")]

    @MainActor private final class Post {
        var alle: [Ereignis] = []
    }

    init() {
        let post = post
        ablauf = Teilablauf(bau: bau, menue: menue) { post.alle.append($0) }
        ablauf.istVorne(true)
    }

    private func melde(_ ziel: String?, fertig: Bool, fehler: Bool = false, nochDa: Bool = false) {
        menue.rueckmeldung!(.init(ziel: ziel, fertig: fertig, fehler: fehler, menueNochDa: nochDa))
    }

    @Test func zuerstMenueOffenDannDasErgebnis() {
        ablauf.teile(ausEnde: true)
        #expect(post.alle.isEmpty)
        bau.fertig!(dateien)
        #expect(menue.gezeigt == [dateien])
        #expect(post.alle.isEmpty)
        menue.offen!(true)
        melde(Teilablauf.airDrop, fertig: true)
        #expect(post.alle == [.teilen(.menueOffen), .teilen(.gesendet(mit: .airDrop, ausEnde: true))])
        #expect(!ablauf.laeuft)
    }

    @Test func nurAirDropUndNachrichtenZaehlenAlsGesendet() {
        func ergebnis(_ ziel: String?, fertig: Bool = true, fehler: Bool = false) -> Ereignis.Teilen {
            Teilablauf.ergebnis(.init(ziel: ziel, fertig: fertig, fehler: fehler, menueNochDa: false), ausEnde: false)
        }
        #expect(ergebnis("com.apple.UIKit.activity.AirDrop") == .gesendet(mit: .airDrop, ausEnde: false))
        #expect(ergebnis("com.apple.UIKit.activity.Message") == .gesendet(mit: .nachrichten, ausEnde: false))
        #expect(ergebnis("com.apple.UIKit.activity.Mail") == .anderesZiel)
        #expect(ergebnis("com.apple.UIKit.activity.CopyToPasteboard") == .anderesZiel)
        #expect(ergebnis("com.apple.DocumentManagerUICore.SaveToFiles") == .nurGesichert)
        #expect(ergebnis(nil) == .anderesZiel)
        #expect(ergebnis("com.apple.UIKit.activity.AirDrop", fertig: false) == .abgebrochen)
        #expect(ergebnis(nil, fertig: false) == .abgebrochen)
        #expect(ergebnis("com.apple.UIKit.activity.AirDrop", fertig: true, fehler: true) == .kaputt)
    }

    @Test func brichtSieNurEinZielAbStehtDasMenueNochDa() {
        ablauf.teile(ausEnde: false)
        bau.fertig!(dateien)
        menue.offen!(true)
        melde("com.apple.UIKit.activity.Mail", fertig: false, nochDa: true)
        #expect(post.alle == [.teilen(.menueOffen)])
        melde(Teilablauf.nachrichten, fertig: true)
        #expect(post.alle.last == .teilen(.gesendet(mit: .nachrichten, ausEnde: false)))
        melde(nil, fertig: false)      // iOS meldet sich noch einmal
        #expect(post.alle.count == 2)
    }

    @Test func gehtDasBauenNichtHeisstEsKaputt() {
        ablauf.teile(ausEnde: false)
        bau.fertig!(nil)
        #expect(post.alle == [.teilen(.kaputt)])
        ablauf.teile(fertige: [])
        #expect(post.alle.count == 2)
        #expect(menue.gezeigt.isEmpty)
    }

    @Test func gehtDasMenueNichtAufHeisstEsKaputt() {
        ablauf.teile(ausEnde: false)
        bau.fertig!(dateien)
        menue.offen!(false)
        #expect(post.alle == [.teilen(.kaputt)])
    }

    @Test func imHintergrundFertigGehtDasMenueErstVorneAuf() {
        ablauf.teile(ausEnde: false)
        ablauf.istVorne(false)
        bau.fertig!(dateien)
        #expect(menue.gezeigt.isEmpty)
        ablauf.istVorne(true)
        #expect(menue.gezeigt.count == 1)
        ablauf.istVorne(true)
        #expect(menue.gezeigt.count == 1)
    }

    @Test func abgebrochenKommtNichtsMehr() {
        ablauf.teile(ausEnde: false)
        let alt = bau.fertig!
        ablauf.brichAb()
        #expect(bau.abgebrochen == 1)
        alt(dateien)
        #expect(menue.gezeigt.isEmpty)
        #expect(post.alle.isEmpty)
        // Der naechste Lauf nimmt nichts vom alten
        ablauf.teile(ausEnde: false)
        alt(dateien)
        #expect(menue.gezeigt.isEmpty)
        bau.fertig!(dateien)
        #expect(menue.gezeigt.count == 1)
    }

    @Test func abgebrochenWaehrendEsAufgeht() {
        ablauf.teile(ausEnde: false)
        bau.fertig!(dateien)
        ablauf.brichAb()
        #expect(menue.geschlossen == 1)
        #expect(post.alle == [.teilen(.abgebrochen)])
        menue.offen!(true)
        #expect(post.alle.count == 1)
    }

    @Test func rohdateienSindKopienUndGesperrteFehlen() throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let ziel = ordner.appendingPathComponent("teilen")
        try FileManager.default.createDirectory(at: ziel, withIntermediateDirectories: true)
        try Data("alt".utf8).write(to: ziel.appendingPathComponent("von-gestern.json"))
        try Data("kaputt".utf8).write(to: ordner.appendingPathComponent("protokoll.json"))
        let kopien = Rohdateien.kopiere(["protokoll.json", "protokoll-1.json"], von: ordner, nach: ziel)
        #expect(kopien.map(\.lastPathComponent) == ["protokoll.json"])
        #expect(try Data(contentsOf: #require(kopien.first)) == Data("kaputt".utf8))
        #expect(try FileManager.default.contentsOfDirectory(atPath: ziel.path) == ["protokoll.json"])
        #expect(FileManager.default.fileExists(atPath: ordner.appendingPathComponent("protokoll.json").path))
    }

    /// Kaeme eine unlesbare Datei als leere mit, saehe es fuer Kevin so aus, als waere das Protokoll leer.
    @Test func unlesbareRohdateienStehenBeimNamen() throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let ziel = ordner.appendingPathComponent("teilen")
        // Ein Ordner statt einer Datei laesst sich nicht lesen, so wie eine gesperrte.
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("protokoll.json"), withIntermediateDirectories: true)
        try Data("heil".utf8).write(to: ordner.appendingPathComponent("protokoll-1.json"))
        var unlesbar = ["protokoll.json"]
        // Nur in Linux: Die Datei nennt eine andere Laenge, als sie hat. Data(contentsOf:) merkt davon nichts.
        if FileManager.default.fileExists(atPath: "/proc/version") {
            try FileManager.default.createSymbolicLink(atPath: ordner.appendingPathComponent("protokoll-2.json").path, withDestinationPath: "/proc/version")
            unlesbar.append("protokoll-2.json")
        }
        let kopien = Rohdateien.kopiere(["protokoll.json", "protokoll-1.json", "protokoll-2.json", "protokoll-3.json"], von: ordner, nach: ziel)
        #expect(kopien.map(\.lastPathComponent) == ["protokoll-1.json", "nicht-lesbar.txt"])
        #expect(try FileManager.default.contentsOfDirectory(atPath: ziel.path).sorted() == ["nicht-lesbar.txt", "protokoll-1.json"])
        let zettel = try String(contentsOf: #require(kopien.last), encoding: .utf8)
        for name in unlesbar {
            #expect(zettel.contains("\n\(name): "), "\(name) fehlt")
        }
        #expect(!zettel.contains("protokoll-1.json") && !zettel.contains("protokoll-3.json"), "die eine ist da, die andere gibt es nicht")
        #expect(zettel.contains("nicht leer"))
    }

    /// Ist gar keine lesbar, geht trotzdem etwas hinaus: der Zettel.
    @Test func sindAlleUnlesbarKommtDerZettelAllein() throws {
        let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: ordner.appendingPathComponent("protokoll.json"), withIntermediateDirectories: true)
        let kopien = Rohdateien.kopiere(["protokoll.json"], von: ordner, nach: ordner.appendingPathComponent("teilen"))
        #expect(kopien.map(\.lastPathComponent) == ["nicht-lesbar.txt"])
        #expect(Rohdateien.kopiere(["gibt-es-nicht.json"], von: ordner, nach: ordner.appendingPathComponent("teilen")).isEmpty)
    }
}

struct SeitenquelleTests {
    private static let kennung = UUID(uuidString: "5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11")!
    private let quelle = Seitenquelle(
        lies: { $0 == "seite.js" || $0 == "index.html" || $0 == "seite.css" ? Data($0.utf8) : Data("geheim".utf8) },
        foto: { $0 == Self.kennung ? Data([1, 2]) : nil })

    private func datei(_ adresse: String) -> Seitenquelle.Datei? {
        quelle.datei(URL(string: adresse))
    }

    @Test func dieDreiDateienUndDasFoto() {
        #expect(datei("seite://app/index.html")?.art == "text/html")
        #expect(datei("seite://app/seite.css")?.art == "text/css")
        #expect(datei("seite://app/seite.js")?.kopfzeilen["Content-Type"] == "text/javascript; charset=utf-8")
        #expect(datei("seite://app/seite.js")?.kopfzeilen["Cache-Control"] == "no-store")
        #expect(datei("seite://app/bild/\(Self.kennung.uuidString).jpg")?.art == "image/jpeg")
        #expect(datei("seite://app/bild/\(Self.kennung.uuidString).jpg")?.kopfzeilen["Content-Length"] == "2")
    }

    @Test(arguments: [
        "seite://app/", "seite://app/protokoll.json", "seite://app/../protokoll.json", "seite://app/bild/../../protokoll.json",
        "seite://app/bild/00000000-0000-0000-0000-000000000000.jpg", "seite://app/bild/protokoll.jpg", "seite://fremd/index.html",
        "https://app/index.html", "seite://app/bild/%2e%2e/index.html", "seite://app/index.html/", "seite://a@app/index.html",
        "seite://app:80/index.html",
    ])
    func sonstNichts(_ adresse: String) {
        #expect(datei(adresse) == nil || adresse == "seite://app/index.html/")
    }

    @Test func dieWebansichtBleibtAufIhrerSeite() {
        #expect(Seitenquelle.darfHin(URL(string: "seite://app/index.html")))
        #expect(!Seitenquelle.darfHin(URL(string: "https://www.loopkit.org")))
        #expect(!Seitenquelle.darfHin(URL(string: "looptest://manual-bolus")))
        #expect(!Seitenquelle.darfHin(URL(string: "seite://app/bild/\(Self.kennung.uuidString).jpg")))
        #expect(!Seitenquelle.darfHin(URL(string: "about:blank")))
        #expect(!Seitenquelle.darfHin(nil))
    }
}

struct FotoablageTests {
    private let ordner = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("bild")

    @Test func jedesFotoBekommtEineNeueKennung() throws {
        let fotos = Fotoablage(ordner: ordner)
        let eins = try #require(fotos.lege(Data([1])))
        let zwei = try #require(fotos.lege(Data([1])))
        #expect(eins != zwei)
        #expect(fotos.lies(eins) == Data([1]))
        #expect(fotos.istDa(zwei))
        fotos.loesche(eins)
        #expect(!fotos.istDa(eins))
        #expect(fotos.istDa(zwei))
    }

    @Test func aufraeumenLaesstDasGeltendeUndDasEbenGewaehlte() throws {
        let gestern = Fotoablage(ordner: ordner)
        let alt = try #require(gestern.lege(Data([1])))
        let gilt = try #require(gestern.lege(Data([2])))
        let heute = Fotoablage(ordner: ordner)
        let eben = try #require(heute.lege(Data([3])))
        try Data([9]).write(to: ordner.appendingPathComponent("anderes.txt"))
        heute.raeumeAuf(behalte: gilt)
        #expect(!heute.istDa(alt))
        #expect(heute.istDa(gilt))
        #expect(heute.istDa(eben))
        #expect(FileManager.default.fileExists(atPath: ordner.appendingPathComponent("anderes.txt").path))
    }

    @Test func gehtDasSchreibenNichtGibtEsKeineKennung() throws {
        try FileManager.default.createDirectory(at: ordner.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([1]).write(to: ordner)      // Eine Datei, wo der Ordner sein sollte
        #expect(Fotoablage(ordner: ordner).lege(Data([1])) == nil)
        #expect(Fotoablage(ordner: ordner).lege(Data()) == nil)
    }
}

struct TastaturTests {
    private let ansicht = CGRect(x: 0, y: 30, width: 393, height: 822)

    @Test func verdecktGenauWasUnterDerTastaturLiegt() {
        #expect(Tastatur.verdeckt(ansicht: ansicht, tastatur: CGRect(x: 0, y: 516, width: 393, height: 336)) == 336)
        #expect(Tastatur.verdeckt(ansicht: ansicht, tastatur: CGRect(x: 0, y: 852, width: 393, height: 336)) == 0)
        #expect(Tastatur.verdeckt(ansicht: ansicht, tastatur: .zero) == 0)
        #expect(Tastatur.verdeckt(ansicht: ansicht, tastatur: CGRect(x: 60, y: 400, width: 200, height: 200)) == 0)
        #expect(Tastatur.verdeckt(ansicht: ansicht, tastatur: CGRect(x: 0, y: -10, width: 393, height: 900)) == 822)
    }
}

@MainActor
struct HintergrundzeitTests {
    private let bitte = SpielZeitbitte()

    @Test func fuerAllesZusammenEineBitte() {
        let zeit = Hintergrundzeit(bitte) { _ in }
        let eins = zeit.halte()
        let zwei = zeit.halte()
        #expect(bitte.gebeten == 1)
        zeit.lasse(eins)
        zeit.lasse(eins)
        #expect(bitte.beendet.isEmpty)
        zeit.lasse(zwei)
        #expect(bitte.beendet == [1])
        zeit.lasse(zwei)
        #expect(bitte.beendet == [1])
    }

    @Test func nachDemAblaufGiltDieNaechsteBitteFuerSich() {
        let zeit = Hintergrundzeit(bitte) { _ in }
        let eins = zeit.halte()
        let alterAblauf = bitte.offene[1]!
        bitte.laufeAb()
        #expect(bitte.beendet == [1])
        let zwei = zeit.halte()
        #expect(bitte.gebeten == 2)
        alterAblauf()
        #expect(bitte.beendet == [1])
        zeit.lasse(eins)
        #expect(bitte.beendet == [1])
        zeit.lasse(zwei)
        #expect(bitte.beendet == [1, 2])
    }

    @Test func gibtIosKeineZeitGehtEsOhne() {
        bitte.gibtKeine = true
        let zeit = Hintergrundzeit(bitte) { _ in }
        zeit.lasse(zeit.halte())
        #expect(bitte.beendet.isEmpty)
    }

    @Test func laeuftSieGleichAbWirdSieTrotzdemBeendet() {
        bitte.laeuftSofortAb = true
        let zeit = Hintergrundzeit(bitte) { _ in }
        let halt = zeit.halte()
        #expect(bitte.beendet == [1])
        zeit.lasse(halt)
        #expect(bitte.beendet == [1])
    }
}

@MainActor
struct NotseitenlaufTests {
    @MainActor private final class Post {
        var texte: [String] = []
        var unlesbar = false
        var koepfe: [(was: String, nummer: UUID)] {
            texte.map { text in
                let felder = try! JSONSerialization.jsonObject(with: Data(text.utf8)) as! [String: Any]
                return ((felder["inhalt"] as! [String: Any])["was"] as! String, Auftragskopf(text)!.nummer)
            }
        }
    }

    private let post = Post()
    private let lauf: Notseitenlauf

    init() {
        let post = post
        lauf = Notseitenlauf(
            jetzt: { Zeitpunkt(text: "2027-02-03T12:41:33.412+01:00") }, istUnlesbar: { post.unlesbar }, schicke: { post.texte.append($0) })
    }

    private func antwort(_ nummer: UUID, _ grund: String?) -> Standkopf.Antwort {
        Standkopf(SpielKern.stand(1, "antwort", nummer: nummer, auftrag: "teilen", ok: grund == nil, grund: grund))!.antwort!
    }

    @Test func lesbarSchicktDatenUnlesbarRohdateien() {
        lauf.sendeDateien()
        #expect(post.koepfe.map(\.was) == ["daten"])
        lauf.nimm(.teilen(.gesendet(mit: .airDrop, ausEnde: false)))
        #expect(lauf.meldung.text == "An AirDrop übergeben.")
        post.unlesbar = true
        lauf.sendeDateien()
        #expect(post.koepfe.map(\.was) == ["daten", "rohdateien"])
    }

    @Test func wechseltDasProtokollDazwischenGehtEsMitDemAnderen() {
        lauf.sendeDateien()
        lauf.nimm(antwort(post.koepfe[0].nummer, "falsche_phase"))
        #expect(post.koepfe.map(\.was) == ["daten", "rohdateien"])
        lauf.nimm(antwort(post.koepfe[1].nummer, "falsche_phase"))
        #expect(post.koepfe.count == 2)
        #expect(lauf.meldung == .hatNichtGeklappt)
    }

    @Test func zweimalTippenSchicktEinmal() {
        lauf.sendeDateien()
        lauf.sendeDateien()
        #expect(post.texte.count == 1)
        #expect(!lauf.darfSenden)
        lauf.nimm(antwort(UUID(), "feld"))      // gehoert jemand anderem
        #expect(lauf.meldung == .wirdVorbereitet)
        lauf.nimm(antwort(post.koepfe[0].nummer, nil))
        #expect(lauf.meldung == .wirdVorbereitet)
        lauf.nimm(.teilen(.menueOffen))
        #expect(lauf.darfSenden)
    }

    @Test func wirdSchonGebautWartetSie() {
        lauf.sendeDateien()
        lauf.nimm(antwort(post.koepfe[0].nummer, "beschaeftigt"))
        #expect(lauf.meldung == .wirdVorbereitet)
        lauf.nimm(.teilen(.kaputt))
        #expect(lauf.meldung == .hatNichtGeklappt)
        #expect(lauf.darfSenden)
    }

    /// Der Kern prueft jedes Feld. Lehnt er ihn ab, kaeme niemand an die Dateien.
    @Test func derAuftragPasstZumVertrag() throws {
        lauf.sendeDateien()
        let felder = try #require(try JSONSerialization.jsonObject(with: Data(post.texte[0].utf8)) as? [String: Any])
        #expect(Set(felder.keys) == ["bruecke", "auftrag", "nummer", "jetzt", "inhalt"])
        #expect(felder["jetzt"] as? String == "2027-02-03T12:41:33.412+01:00")
    }
}
