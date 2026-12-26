import Foundation
import Kern
import Testing
@testable import Huelle

@MainActor
struct SeitenlaufTests {

    // MARK: Entstehen

    @Test func seiteEntstehtErstGanzVorne() {
        let w = Spielwelt()
        w.lauf.starte(.hinten)
        w.uhr.vor(600)
        #expect(w.gebaut.isEmpty)
        #expect(w.kern.rueckkehren == 0)
        #expect(w.kern.anlaesse.count == 1)      // die Zeitzone, auch ohne Fenster
        w.lauf.kommtNachVorne()
        #expect(w.gebaut.isEmpty)
        w.lauf.wirdAktiv(lebt: false)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func entstehtSieErstWennDieAppSchonVorneIst() {
        let w = Spielwelt().oeffne()
        #expect(w.gebaut.count == 1)
        #expect(w.kern.rueckkehren == 1)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func rueckkehrGehtVorAllemAnderenHinueber() {
        let w = Spielwelt().oeffne()
        w.sperre(3600)
        let bisher = w.uebergeben.count
        w.lauf.kommtNachVorne()
        // Noch bevor die App bedienbar ist
        #expect(w.lauf.lage == .sichtbar)
        #expect(w.uebergeben.count == bisher + 1)
        #expect(Standkopf(w.uebergeben.last!.text)?.anlass == "rueckkehr")
    }

    // MARK: Fristen beim Laden

    @Test func ohneLadenNachDreissigSekundenNeu() {
        let w = Spielwelt()
        w.fehler = [.schicktKeinLaden]
        w.lauf.starte(.vorne)
        w.uhr.vor(29.9)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.2)
        #expect(w.gebaut.count == 2)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
        #expect(w.notseiten == 0)
    }

    @Test func dreimalOhneLadenIstNotseite() {
        let w = Spielwelt()
        w.immer = .schicktKeinLaden
        w.lauf.starte(.vorne)
        w.uhr.vor(89)
        #expect(w.notseiten == 0)
        w.uhr.vor(2)
        #expect(w.gebaut.count == 3)
        #expect(w.notseiten == 1)
        #expect(w.lauf.zustand == .notseite)
        #expect(!w.kern.auftraege.contains("laden"))
    }

    @Test func ohneBildNachZehnSekundenNeu() {
        let w = Spielwelt()
        w.fehler = [.zeichnetNichts]
        w.lauf.starte(.vorne)
        w.uhr.vor(10.2)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.2)
        #expect(w.gebaut.count == 2)
    }

    @Test func dreimalOhneBildIstNotseite() {
        let w = Spielwelt()
        w.immer = .zeichnetNichts
        w.lauf.starte(.vorne)
        w.uhr.vor(60)
        #expect(w.gebaut.count == 3)
        #expect(w.notseiten == 1)
        #expect(w.kern.auftraege.filter { $0 == "laden" }.count == 3)      // beim dritten legt der Kern die Eingabe weg
    }

    /// Einmal kein `laden`, dann zweimal kein Bild: Erst der dritte Versuch mit `laden` ist ohne die Eingabe.
    @Test func gezaehltWirdJeFehlerFuerSich() {
        let w = Spielwelt()
        w.fehler = [.schicktKeinLaden, .zeichnetNichts, .zeichnetNichts, .keiner]
        w.lauf.starte(.vorne)
        w.uhr.vor(60)
        #expect(w.gebaut.count == 4)
        #expect(w.notseiten == 0)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func nachEinemBildZaehltAllesVonVorn() {
        let w = Spielwelt()
        w.fehler = [.zeichnetNichts, .zeichnetNichts, .keiner, .zeichnetNichts, .zeichnetNichts, .keiner]
        w.lauf.starte(.vorne)
        w.uhr.vor(40)
        #expect(w.lauf.zustand == .steht)
        w.lauf.wirfSeiteWeg()
        w.uhr.vor(40)
        #expect(w.lauf.zustand == .steht)
        #expect(w.notseiten == 0)
    }

    @Test func dieZeitZaehltNurGanzVorne() {
        let w = Spielwelt()
        w.fehler = [.schicktKeinLaden]
        w.lauf.starte(.vorne)
        w.uhr.vor(20)
        w.sperre(500)
        #expect(w.gebaut.count == 1)
        w.lauf.kommtNachVorne()
        w.uhr.vor(500)      // unter einer Frage von iOS
        #expect(w.gebaut.count == 1)
        w.lauf.wirdAktiv(lebt: true)
        w.uhr.vor(9)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(1.2)
        #expect(w.gebaut.count == 2)
    }

    @Test func verdecktZaehltNicht() {
        let w = Spielwelt().oeffne()
        w.seite!.fehler = .haengt
        w.istVerdeckt = true
        w.sperre(5)
        w.entsperre()
        w.uhr.vor(303)
        #expect(w.gebaut.count == 1)
        w.istVerdeckt = false
        // Sie bekommt danach noch wenigstens ganze 5 Sekunden
        w.uhr.vor(5)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(5.1)
        #expect(w.gebaut.count == 2)
    }

    /// Stand der Hauptthread still, liegt das Bild vielleicht schon da und ist nur noch nicht gelesen.
    @Test func stehtDieAppSelbstStillWirdNichtNeuGebaut() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .wartetAufBild)
        w.uhr.steheStill(30)
        #expect(w.gebaut.count == 1)
        w.seite!.vomKern(Standkopf(w.uebergeben.last!.text)!)
        w.offeneUebergaben.last!(.angekommen)
        #expect(w.lauf.zustand == .steht)
        w.uhr.vor(5)
        #expect(w.gebaut.count == 1)
    }

    @Test func stehtSieStillUndEsKommtTrotzdemNichtsWirdNeuGebaut() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        w.uhr.steheStill(30)
        w.uhr.vor(1.1)
        #expect(w.gebaut.count == 2)
    }

    @Test func schweigtDerKernBleibtSieNichtWeiss() {
        let w = Spielwelt()
        w.kern.antwortetGleich = false
        w.lauf.starte(.vorne)
        w.uhr.vor(29)
        #expect(w.lauf.zustand == .wartetAufAntwort)
        #expect(w.kern.auftraege == ["laden", "laden"], "die Seite hat einmal nachgefragt")
        w.uhr.vor(2)
        #expect(w.gebaut.count == 1)      // eine neue bekaeme auch nichts
        #expect(w.lauf.zustand == .notseite)
    }

    /// Die Zeit im Hintergrund zaehlt nicht, und die Rueckkehr schenkt keine neue, solange der Kern schweigt.
    @Test func schweigtDerKernAuchNachDerRueckkehr() {
        let w = Spielwelt()
        w.kern.antwortetGleich = false
        w.lauf.starte(.vorne)
        w.uhr.vor(20.3)
        w.sperre(60)
        w.entsperre()
        w.uhr.vor(9.5)
        #expect(w.lauf.zustand == .wartetAufAntwort)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .notseite)
    }

    /// Eine Seite, die schon stand, faengt von vorn an, weil auf ihren Auftrag nichts kam. Auch dann fragt sie alle 15 Sekunden nach.
    @Test func verstummtDerKernSpaeterKommtDieNotseiteAuch() {
        let w = Spielwelt().oeffne()
        w.kern.antwortetGleich = false
        w.seite?.lade(neu: true)
        w.uhr.vor(29.5)
        #expect(w.lauf.zustand == .wartetAufAntwort)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .notseite)
    }

    /// Antwortet er erst nach dem Nachfragen, steht die Seite trotzdem. Die zweite Antwort auf dasselbe `laden` stoert nicht.
    @Test func antwortetDerKernSpaetStehtDieSeite() {
        let w = Spielwelt()
        w.kern.antwortetGleich = false
        w.lauf.starte(.vorne)
        w.uhr.vor(20)
        w.kern.arbeite()
        w.uhr.vor(60)
        #expect(w.lauf.zustand == .steht)
        #expect(w.gebaut.count == 1)
        #expect(w.seite?.laufend == w.kern.laufend)
    }

    @Test func abgelehntesLadenFuehrtZurNotseite() {
        let w = Spielwelt()
        w.kern.lehntLadenAb = true
        w.lauf.starte(.vorne)
        w.uhr.vor(5)
        #expect(w.gebaut.count == 3)
        #expect(w.lauf.zustand == .notseite)
    }

    // MARK: Die Seite sagt selbst, dass es nicht geht

    @Test func konnteSieDenStandNieNehmenWirdNeuGebaut() {
        let w = Spielwelt()
        // Zweimal, denn erst beim dritten Laden legt der Kern die Eingabe weg
        w.fehler = [.kannDenStandNichtNehmen, .kannDenStandNichtNehmen]
        w.lauf.starte(.vorne)
        w.uhr.vor(2)
        #expect(w.gebaut.count == 3)
        #expect(w.lauf.zustand == .steht)
    }

    /// Gefunden vom Zufallstest: Die Meldung kommt kurz vor „ganz vorne“ oder unter einer Frage von iOS.
    @Test func gehtEsNichtWaehrendDieAppNichtVorneIstEntstehtDieNeueSpaeter() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        w.lauf.wirdInaktiv()
        w.seite!.schicke("gezeichnet", #"{"laufend":1,"ok":false,"zeichen":0}"#)
        #expect(w.gebaut.count == 1)
        w.lauf.wirdAktiv(lebt: true)
        #expect(w.gebaut.count == 2)
    }

    /// Entscheidung 30: vor der Notseite immer zuerst einmal neu bauen.
    @Test func scheitertAuchHeuteWirdEinmalNeuGebautDannNotseite() {
        let w = Spielwelt()
        w.fehler = [.kannNichtZeichnen, .kannNichtZeichnen]
        w.lauf.starte(.vorne)
        w.uhr.vor(5)
        #expect(w.gebaut.count == 2)
        #expect(w.lauf.zustand == .notseite)
        let gut = Spielwelt()
        gut.fehler = [.kannNichtZeichnen]
        gut.lauf.starte(.vorne)
        gut.uhr.vor(5)
        #expect(gut.gebaut.count == 2)
        #expect(gut.lauf.zustand == .steht)
    }

    @Test func danachZaehltAuchEinAnderesScheitern() {
        let w = Spielwelt()
        w.fehler = [.kannNichtZeichnen, .zeichnetNichts]
        w.lauf.starte(.vorne)
        w.uhr.vor(20)
        #expect(w.gebaut.count == 2)
        #expect(w.lauf.zustand == .notseite)
    }

    /// Zeichnet sie nach jedem Bauen und scheitert gleich danach wieder, flackerte sie sonst ohne Ende.
    @Test func stehtSieImmerNurKurzKommtDieNotseite() {
        let w = Spielwelt().oeffne()
        for _ in 0..<3 {
            #expect(w.lauf.zustand == .steht)
            w.seite!.meldeBild(ok: false)
            w.uhr.vor(2)
        }
        #expect(w.gebaut.count == 3)
        #expect(w.lauf.zustand == .notseite)
        // Ueber den Tag verteilt ist es keine Schleife
        let selten = Spielwelt().oeffne()
        for _ in 0..<5 {
            selten.seite!.meldeBild(ok: false)
            selten.uhr.vor(61)
            #expect(selten.lauf.zustand == .steht)
        }
    }

    @Test func nullZeichenSindKeinBild() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        let laufend = w.uebergeben.last!.laufend
        w.seite!.schicke("gezeichnet", #"{"laufend":\#(laufend),"ok":true,"zeichen":0}"#)
        #expect(w.lauf.zustand == .wartetAufBild)
        w.seite!.schicke("gezeichnet", #"{"laufend":\#(laufend - 1),"ok":true,"zeichen":40}"#)
        #expect(w.lauf.zustand == .wartetAufBild)
        w.seite!.schicke("gezeichnet", #"{"laufend":\#(laufend),"ok":true,"zeichen":40}"#)
        #expect(w.lauf.zustand == .steht)
    }

    // MARK: Rueckkehr

    @Test func antwortetSieNachDerRueckkehrNichtNachFuenfSekundenNeu() {
        let w = Spielwelt().oeffne()
        w.sperre(3600)
        w.seite!.fehler = .haengt
        w.entsperre()
        w.uhr.vor(4.9)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.2)
        #expect(w.gebaut.count == 2)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
    }

    /// Der alte Stand ist noch unterwegs, WebKit hat ihn nie bestaetigt. Die 5 Sekunden gelten trotzdem.
    @Test func haengtSchonDieUebergabeDavorGeltenDieFuenfSekundenAuch() {
        let w = Spielwelt().oeffne()
        w.seite!.fehler = .haengt
        w.kern.schicke("minute")
        w.sperre(100)
        w.entsperre()
        w.uhr.vor(5.1)
        #expect(w.gebaut.count == 2)
    }

    @Test func einAltesBildReichtNachDerRueckkehrNicht() {
        let w = Spielwelt().oeffne()
        let alt = w.uebergeben.last!.laufend
        w.sperre(60)
        w.uebergabeDauer = nil
        w.entsperre()
        w.seite!.schicke("gezeichnet", #"{"laufend":\#(alt),"ok":true,"zeichen":500}"#)
        w.uhr.vor(5.1)
        #expect(w.gebaut.count == 2)
    }

    @Test func jedeRueckkehrZaehltNeu() {
        let w = Spielwelt().oeffne()
        w.seite!.fehler = .haengt
        for _ in 0..<4 {
            w.sperre(10)
            w.entsperre()
            w.uhr.vor(3)
        }
        #expect(w.gebaut.count == 1)
        w.uhr.vor(2.1)
        #expect(w.gebaut.count == 2)
    }

    /// Nach der Rueckkehr steht zuerst eine Frage von iOS da. Die Seite darf so lange schweigen, wie sie will.
    @Test func zwischenRueckkehrUndGanzVorneZaehltNichts() {
        let w = Spielwelt().oeffne()
        w.sperre(10)
        w.uebergabeDauer = nil
        w.lauf.kommtNachVorne()
        w.uhr.vor(120)
        w.lauf.wirdAktiv(lebt: true)
        w.uhr.vor(4.9)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.2)
        #expect(w.gebaut.count == 2)
    }

    @Test func gesperrtBeimLadenGehtLadenNochEinmalHinueber() {
        let w = Spielwelt()
        w.kern.antwortetGleich = false
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        w.sperre(1)
        w.kern.arbeite()      // die Antwort faellt in den Hintergrund
        #expect(w.uebergeben.isEmpty)
        w.kern.antwortetGleich = true
        w.entsperre()
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
        #expect(w.gebaut.count == 1)
        #expect(w.kern.auftraege.filter { $0 == "laden" }.count == 2)
    }

    @Test func gesperrtVorDemBildBekommtSieFuenfSekunden() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        w.uhr.vor(10)      // noch rund 0,3 Sekunden uebrig
        w.sperre(100)
        w.entsperre()
        w.uhr.vor(4.5)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.6)
        #expect(w.gebaut.count == 2)
    }

    // MARK: Weggeworfen

    @Test func imHintergrundWeggeworfenEntstehtSieErstVorneNeu() {
        let w = Spielwelt().oeffne()
        w.sperre(10)
        w.lauf.istAbgestuerzt(1)
        w.uhr.vor(1000)
        #expect(w.gebaut.count == 1)
        w.lauf.kommtNachVorne()
        #expect(w.gebaut.count == 1)
        w.lauf.wirdAktiv(lebt: false)
        #expect(w.gebaut.count == 2)
        #expect(w.gebaut.allSatisfy { $0.lage == .vorne })
    }

    /// Der Aufruf kommt manchmal zwischen Rueckkehr und „ganz vorne“.
    @Test func zwischenRueckkehrUndVorneWeggeworfen() {
        let w = Spielwelt().oeffne()
        w.sperre(10)
        w.lauf.kommtNachVorne()
        w.lauf.istAbgestuerzt(1)
        #expect(w.gebaut.count == 1)
        w.lauf.wirdAktiv(lebt: false)
        w.uhr.vor(1)
        #expect(w.gebaut.count == 2)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func weggeworfenOhneMeldung() {
        let w = Spielwelt().oeffne()
        w.sperre(10)
        w.lauf.kommtNachVorne()
        w.lauf.wirdAktiv(lebt: false)
        #expect(w.gebaut.count == 2)
    }

    @Test func imHintergrundWeggeworfenZaehltNieAlsFehlversuch() {
        let w = Spielwelt()
        w.uebergabeDauer = nil
        w.lauf.starte(.vorne)
        for _ in 0..<6 {
            w.uhr.vor(1)
            w.sperre(10)
            w.lauf.istAbgestuerzt(w.gebaut.last!.nummer)
            w.entsperre()
        }
        #expect(w.notseiten == 0)
        #expect(w.gebaut.count == 7)
    }

    @Test func stuerztSieAmStandAbDannBeimDrittenMalNotseite() {
        let w = Spielwelt()
        w.immer = .stuerztAmStandAb
        w.lauf.starte(.vorne)
        w.uhr.vor(5)
        #expect(w.gebaut.count == 3)
        #expect(w.kern.auftraege.filter { $0 == "laden" }.count == 3)
        #expect(w.lauf.zustand == .notseite)
    }

    @Test func flackertNieOhneEnde() {
        let w = Spielwelt().oeffne()
        for _ in 0..<2 {
            w.lauf.istAbgestuerzt(w.gebaut.last!.nummer)
            w.uhr.vor(2)
            #expect(w.lauf.zustand == .steht)
        }
        w.lauf.istAbgestuerzt(w.gebaut.last!.nummer)
        #expect(w.lauf.zustand == .notseite)
    }

    @Test func dreiAbstuerzeUeberStundenSindKeineSchleife() {
        let w = Spielwelt().oeffne()
        for _ in 0..<6 {
            w.lauf.istAbgestuerzt(w.gebaut.last!.nummer)
            w.uhr.vor(61)
        }
        #expect(w.lauf.zustand == .steht)
        #expect(w.gebaut.count == 7)
    }

    @Test func meldungenDerAltenSeiteGeltenNicht() {
        let w = Spielwelt().oeffne()
        let alte = w.seite!
        w.lauf.wirfSeiteWeg()
        w.uhr.vor(1)
        let bisher = w.kern.bekommen.count
        alte.schicke("laden")
        alte.schicke("sichern", #"{"folge":900,"inhalt":null}"#)
        w.lauf.istAbgestuerzt(alte.nummer)
        #expect(w.kern.bekommen.count == bisher)
        #expect(w.gebaut.count == 2)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func webKitSagtBeimUebergebenDassSieWegIst() {
        let w = Spielwelt().oeffne()
        w.uebergabeErgebnis = .seiteWeg
        w.kern.schicke("minute")
        w.uhr.vor(0)
        w.uebergabeErgebnis = .angekommen
        #expect(w.gebaut.count == 2)
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func nimmtSieNichtsMehrAnWirdNeuGebaut() {
        let w = Spielwelt().oeffne()
        w.seite!.fehler = .haengt
        w.kern.schicke("zucker")
        w.uhr.vor(14.9)
        #expect(w.gebaut.count == 1)
        w.uhr.vor(0.2)
        #expect(w.gebaut.count == 2)
    }

    // MARK: Notseite

    @Test func nochmalVersuchenFaengtVonVornAn() {
        let w = Spielwelt()
        w.fehler = [.zeichnetNichts, .zeichnetNichts, .zeichnetNichts, .zeichnetNichts, .zeichnetNichts, .keiner]
        w.lauf.starte(.vorne)
        w.uhr.vor(60)
        #expect(w.lauf.zustand == .notseite)
        w.lauf.versucheNochmal()
        #expect(w.gebaut.count == 4)
        w.uhr.vor(60)
        #expect(w.lauf.zustand == .steht)
        #expect(w.notseiten == 1)
    }

    @Test func aufDerNotseiteBautNiemandVonSelbst() {
        let w = Spielwelt()
        w.immer = .kannNichtZeichnen
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        let gebaut = w.gebaut.count
        w.sperre(100)
        w.entsperre()
        w.lauf.istAbgestuerzt(gebaut)
        w.uhr.vor(1000)
        #expect(w.gebaut.count == gebaut)
        #expect(w.kern.minuten > 10)      // Der Abgleich laeuft weiter
    }

    // MARK: Reihenfolge

    @Test func einStandNachDemAnderen() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = 2
        let bisher = w.uebergeben.count
        for _ in 0..<4 {
            w.kern.schicke("zucker")
        }
        #expect(w.uebergeben.count == bisher + 1)
        w.uhr.vor(2.1)
        #expect(w.uebergeben.count == bisher + 2)
        w.uhr.vor(10)
        #expect(w.uebergeben.count == bisher + 4)
        let nummern = w.uebergeben.map(\.laufend)
        #expect(nummern == nummern.sorted())
    }

    @Test func imHintergrundGehtNichtsHinueber() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = 2
        w.kern.schicke("zucker")
        w.kern.schicke("zucker")
        w.sperre(1)
        let bisher = w.uebergeben.count
        w.kern.schicke("zahl")
        w.uhr.vor(500)
        #expect(w.uebergeben.count == bisher)
        w.uebergabeDauer = 0
        w.entsperre()
        w.uhr.vor(1)
        #expect(w.uebergeben.count == bisher + 1)
        #expect(Standkopf(w.uebergeben.last!.text)?.anlass == "rueckkehr")
    }

    @Test func vorIhremLadenBekommtDieSeiteNichts() {
        let w = Spielwelt()
        w.lauf.starte(.vorne)
        w.kern.schicke("zucker")
        #expect(w.uebergeben.isEmpty)
    }

    @Test func zuerstAntwortenDannEinstellungenOeffnen() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = 0.5
        w.seite!.schicke("einstellungen_oeffnen")
        let antwort = w.kern.laufend
        #expect(w.erfuellt.isEmpty)
        w.uhr.vor(0.6)
        #expect(w.erfuellt == [.einstellungenOeffnen])
        #expect(w.ablauf.suffix(2) == ["angekommen \(antwort)", "wunsch"])
    }

    @Test func haengtDieSeiteGehtEsNachZweiSekundenTrotzdemAuf() {
        let w = Spielwelt().oeffne()
        w.seite!.schicke("einstellungen_oeffnen")
        w.uhr.vor(0)
        #expect(w.erfuellt == [.einstellungenOeffnen])
        w.uebergabeDauer = nil
        w.seite!.schicke("foto_waehlen")
        w.uhr.vor(1.9)
        #expect(w.erfuellt.count == 1)
        w.uhr.vor(0.2)
        #expect(w.erfuellt == [.einstellungenOeffnen, .fotoWaehlen])
        w.uhr.vor(1)
        #expect(w.erfuellt.count == 2)
    }

    @Test func ausDemHintergrundOeffnetSichNichts() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = nil
        w.seite!.schicke("einstellungen_oeffnen")
        w.seite!.schicke("teilen", #"{"was":"daten","aus_ende":false}"#)
        w.sperre(10)
        // Die Dateien werden trotzdem gebaut, das Menue wartet
        #expect(w.erfuellt == [.datenTeilen(ausEnde: false)])
    }

    @Test func abgebrochenesTeilenBautNichtMehr() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = nil
        w.seite!.schicke("teilen", #"{"was":"daten","aus_ende":false}"#)
        w.seite!.schicke("teilen_abbrechen")
        w.uhr.vor(5)
        #expect(w.erfuellt == [.teilenAbbrechen])
    }

    @Test func wunschGehtMitDerSeiteNichtVerloren() {
        let w = Spielwelt().oeffne()
        w.uebergabeDauer = nil
        w.seite!.schicke("teilen", #"{"was":"daten","aus_ende":false}"#)
        w.lauf.istAbgestuerzt(1)
        #expect(w.erfuellt == [.datenTeilen(ausEnde: false)])
    }

    // MARK: Ereignisse

    @Test func ereignisImHintergrundKommtNachDerRueckkehr() {
        let w = Spielwelt().oeffne()
        w.sperre(10)
        w.lauf.nimm(.sensorNichtGefunden(erst: false))
        w.lauf.nimm(.fotoAbgebrochen)
        #expect(w.kern.ereignisse.isEmpty)
        let bisher = w.uebergeben.count
        w.entsperre()
        w.uhr.vor(1)
        #expect(w.kern.ereignisse == [.sensorNichtGefunden(erst: false), .fotoAbgebrochen])
        #expect(w.uebergeben.dropFirst(bisher).compactMap { Standkopf($0.text)?.anlass } == ["rueckkehr", "ereignis", "ereignis"])
    }

    @Test func ereignisOhneSeiteWartetAufDieNaechste() {
        let w = Spielwelt().oeffne()
        w.lauf.istAbgestuerzt(1)
        w.lauf.nimm(.fotoAbgebrochen)
        #expect(w.kern.ereignisse.isEmpty)
        w.uhr.vor(1)
        #expect(w.kern.ereignisse == [.fotoAbgebrochen])
        #expect(Standkopf(w.uebergeben.last!.text)?.anlass == "ereignis")
    }

    @Test func aufDerNotseiteZaehltEinSendenSofort() {
        let w = Spielwelt()
        w.immer = .zeichnetNichts
        w.lauf.starte(.vorne)
        w.uhr.vor(1)
        w.lauf.nimm(.teilen(.gesendet(mit: .airDrop, ausEnde: false)))
        #expect(w.kern.ereignisse.isEmpty)
        w.uhr.vor(60)
        #expect(w.lauf.zustand == .notseite)
        #expect(w.kern.ereignisse.count == 1)
        w.lauf.nimm(.teilen(.abgebrochen))
        #expect(w.kern.ereignisse.count == 2)
    }

    // MARK: Zucker, Minute, Aussehen

    @Test func ersteNachrichtWartetAufDenZuckerspeicher() {
        let w = Spielwelt(zuckerBereit: false)
        w.lauf.starte(.vorne)
        w.uhr.vor(3)
        #expect(w.kern.bekommen.isEmpty)
        #expect(w.zeitbitte.offene.count == 1)      // Um Zeit ist schon gebeten
        w.lauf.zuckerIstBereit()
        #expect(w.kern.auftraege == ["laden"])
        w.uhr.vor(1)
        #expect(w.lauf.zustand == .steht)
    }

    @Test func aberHoechstensFuenfSekunden() {
        let w = Spielwelt(zuckerBereit: false)
        w.lauf.starte(.vorne)
        w.uhr.vor(4.9)
        #expect(w.kern.bekommen.isEmpty)
        w.uhr.vor(0.2)
        #expect(w.kern.auftraege.first == "laden")
    }

    @Test func jedeVolleMinuteNurVorne() {
        let w = Spielwelt().oeffne()
        w.uhr.vor(600)
        #expect(w.kern.minuten == 10)
        w.sperre(600)
        #expect(w.kern.minuten == 10)
        w.entsperre()
        w.uhr.vor(60)
        #expect(w.kern.minuten == 11)
    }

    @Test func minuteBeginntMitDerVollenMinute() {
        let w = Spielwelt()
        w.lauf.starte(.vorne)
        var sekunden: [Double] = []
        var bisher = 0
        for _ in 0..<3000 {
            w.uhr.vor(0.1)
            if w.kern.minuten > bisher {
                bisher = w.kern.minuten
                sekunden.append(w.uhr.wanduhr.timeIntervalSince1970.truncatingRemainder(dividingBy: 60))
            }
        }
        #expect(sekunden.count == 5)
        #expect(sekunden.allSatisfy { $0 < 0.3 })
    }

    @Test func aussehenKommtVorDemStandUndNurWennEsAndersIst() {
        let w = Spielwelt()
        w.kern.modus = "dunkel"
        w.oeffne()
        w.kern.schicke("minute")
        #expect(w.modi == [.dunkel])
        let modus = w.ablauf.firstIndex(of: "modus dunkel")!
        let stand = w.ablauf.firstIndex { $0.hasPrefix("stand") }!
        #expect(modus < stand)
        w.kern.modus = "auto"
        w.kern.schicke("antwort")
        #expect(w.modi == [.dunkel, .auto])
    }

    // MARK: Zeit im Hintergrund

    @Test func umZeitWirdSchonBeimAnnehmenGebeten() {
        let w = Spielwelt().oeffne()
        #expect(w.zeitbitte.offene.isEmpty)
        w.kern.beschaeftigt = true
        w.seite!.schicke("eintrag_anlegen")
        #expect(w.zeitbitte.offene.count == 1)
        w.sperre(8)
        #expect(w.zeitbitte.offene.count == 1)
        w.kern.beschaeftigt = false      // Rechnung und Abgleich sind fertig
        #expect(w.zeitbitte.offene.isEmpty)
        #expect(w.zeitbitte.beendet.count == w.zeitbitte.gebeten)
    }

    @Test func laeuftDieZeitAbWirdSieBeendet() {
        let w = Spielwelt().oeffne()
        w.kern.beschaeftigt = true
        w.seite!.schicke("eintrag_anlegen")
        w.sperre(20)
        w.zeitbitte.laufeAb()
        #expect(w.zeitbitte.offene.isEmpty)
        w.kern.beschaeftigt = false
        #expect(w.zeitbitte.beendet.count == w.zeitbitte.gebeten)
        #expect(Set(w.zeitbitte.beendet).count == w.zeitbitte.gebeten)
    }

    @Test func unlesbareNachrichtBekommtDerKernTrotzdem() {
        let w = Spielwelt().oeffne()
        w.lauf.nimm("kein JSON", von: 1)
        #expect(w.kern.bekommen.last == "kein JSON")
        #expect(w.zeitbitte.offene.isEmpty)
    }
}
