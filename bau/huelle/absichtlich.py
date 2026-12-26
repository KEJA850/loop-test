"""Baut absichtliche Fehler in die Huelle ein. Jeder muss die Tests rot machen, sonst prueft sie niemand.

Laeuft in Ubuntu: python3 absichtlich.py [Teil des Namens] [--teil=1/3]
Arbeitet nur an einer Kopie unter /root/huelle-absicht.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

HIER = Path(__file__).resolve().parent
ZIEL = Path("/root/huelle-absicht")
L, H, T, Q, F, N, U, A, P, E, D, G, W = (n + ".swift" for n in (
    "Seitenlauf", "Hintergrundzeit", "Teilablauf", "Seitenquelle", "Fotoablage", "Notseitenlauf", "Huellenuhr", "Apphuelle", "Pruefschalter", "Pruefseite",
    "TestDatei", "Tagesdateien", "Appangaben"))
S, DR, MA = "Startzeiten.swift", "../../d2/Gespielt/Drehbuch.swift", "../../d2/UITests/Marke.swift"

FEHLER = [
    # Name, Datei, alt, neu
    ("Seite entsteht auch, wenn die App nicht vorne ist", L, "        guard lage == .vorne else {\n            return\n        }\n        seite += 1", "        seite += 1"),
    ("nach der Rueckkehr keine Frist", L, "            erwartet = laufend\n            frist.setze(fristen.nachRueckkehr)", "            erwartet = laufend"),
    ("jedes Bild reicht als Lebenszeichen", L, "guard let erwartet, laufend >= erwartet, zeichen > 0", "guard erwartet != nil, zeichen > 0"),
    ("null Zeichen reichen", L, "laufend >= erwartet, zeichen > 0 else", "laufend >= erwartet else"),
    ("Notseite erst beim vierten Mal", L, "static let versuche = 3", "static let versuche = 4"),
    ("Notseite schon beim zweiten Mal", L, "static let versuche = 3", "static let versuche = 2"),
    ("beide Fehler zaehlen zusammen", L, "ohneLaden >= Self.versuche || ohneBild >= Self.versuche", "ohneLaden + ohneBild >= Self.versuche"),
    ("nach einem Bild wird weitergezaehlt", L, "        ohneLaden = 0\n        ohneBild = 0\n        if messung", "        if messung"),
    ("30 Sekunden bis laden sind 10", L, "var bisLaden = 30.0", "var bisLaden = 10.0"),
    ("10 Sekunden bis zum Bild sind 30", L, "var bisBild = 10.0", "var bisBild = 30.0"),
    ("5 Sekunden nach der Rueckkehr sind 10", L, "var nachRueckkehr = 5.0", "var nachRueckkehr = 10.0"),
    ("im Hintergrund wird geschickt", L, "        // Im Hintergrund schickt die Huelle nichts (bruecke.md 4.2).\n        guard lage != .hinten else {\n            return\n        }\n", ""),
    ("zwei Staende zugleich", L, "guard lage != .hinten, !unterwegs, !ausgang.isEmpty else", "guard lage != .hinten, !ausgang.isEmpty else"),
    ("Einstellungen gehen vor der Antwort auf", L, "guard Self.wartetAufAntwort(wunsch), !ausgang.isEmpty || unterwegs else", "guard false else"),
    ("haengt die Seite, oeffnet sich nie etwas", L, "        uhr.wecke(in: fristen.bisWunsch) { [weak self] in\n            self?.lassWuenscheDurch()\n        }\n", ""),
    ("aus dem Hintergrund oeffnet sich etwas", L, "for wunsch in uebrig where !Self.oeffnetEtwas(wunsch) {", "for wunsch in uebrig {"),
    ("Ereignis geht im Hintergrund an den Kern", L, "if lage != .hinten, zustand == .steht || zustand == .notseite {\n            gibEreignisseFrei()", "if true {\n            gibEreignisseFrei()"),
    ("Ereignis nach der Rueckkehr vergessen", L, "        if zustand == .steht || zustand == .notseite {\n            gibEreignisseFrei()\n        }\n    }\n\n    /// `sceneDidBecomeActive`.", "    }\n\n    /// `sceneDidBecomeActive`."),
    ("Ereignis kommt vor der Rueckkehr", L, "        kern.kehreZurueck()\n        minute.starte()\n        if zustand == .steht || zustand == .notseite {\n            gibEreignisseFrei()\n        }\n", "        gibEreignisseFrei()\n        kern.kehreZurueck()\n        minute.starte()\n"),
    ("auf der Notseite bleiben Ereignisse liegen", L, "        // Auf eine Seite, die es nicht gibt, soll nichts warten: Ein Senden zaehlt trotzdem.\n        gibEreignisseFrei()", ""),
    ("alte Seite darf weiterreden", L, "guard nummer == seite, zustand != .keine, zustand != .notseite else {\n            // Was", "guard zustand != .notseite else {\n            // Was"),
    ("Absturz der alten Seite trifft die neue", L, "guard nummer == seite, zustand != .keine, zustand != .notseite else {\n            return\n        }\n        guard lage == .vorne", "guard zustand != .keine, zustand != .notseite else {\n            return\n        }\n        guard lage == .vorne"),
    ("im Hintergrund weggeworfen zaehlt als Fehlversuch", L, "            melde(\"Webansicht im Hintergrund weggeworfen\")\n            vergissSeite()\n            return", "            istGescheitert()\n            return"),
    ("Absturzschleife ohne Ende", L, "static let abstuerze = 3", "static let abstuerze = 300"),
    ("Abstuerze verjaehren nie", L, "static let absturzzeit = 60.0", "static let absturzzeit = 6e9"),
    ("weg ohne Meldung faellt nicht auf", L, "} else if !lebt, zustand == .steht {", "} else if false {"),
    ("vor der Notseite wird nicht neu gebaut", L, "ohneBild = max(ohneBild + 1, Self.versuche - 1)", "ohneBild = Self.versuche"),
    ("nach Heute noch dreimal versuchen", L, "ohneBild = max(ohneBild + 1, Self.versuche - 1)", "ohneBild += 1"),
    ("schon beim zweiten Mal aufgeben, wenn sie den Stand nicht nehmen konnte", L, "guard let antwortLaufend, laufend >= antwortLaufend else {", "guard true else {"),
    ("steht immer nur kurz, ohne Ende", L, "if zustand == .steht, istEineSchleife() {", "if false {"),
    ("abgelehntes laden bleibt weiss", L, "            melde(\"laden abgelehnt: \\(antwort.grund ?? \"\")\")\n            istGescheitert()\n", ""),
    ("schweigender Kern bleibt weiss", L, "            melde(\"Kern antwortet nicht auf laden\")\n            gibAuf()", "            melde(\"Kern antwortet nicht auf laden\")"),
    ("haengende Uebergabe faellt nicht auf", L, "            uebergabefrist.setze(fristen.bisUebergabe)\n", ""),
    ("unter dem Teilen-Menue wird neu gebaut", L, "return verdeckt || self[keyPath: warVerdeckt]", "return false"),
    ("danach keine neue Zeit", L, "return verdeckt || self[keyPath: warVerdeckt]", "return verdeckt"),
    ("erste Nachricht wartet nicht auf den Zucker", L, "        guard zuckerBereit else {\n            eingang.append((text, halt))\n            return\n        }\n", ""),
    ("sie wartet fuer immer auf den Zucker", L, "        uhr.wecke(in: fristen.bisZucker) { [weak self] in\n            self?.lassNachrichtenDurch()\n        }\n", ""),
    ("Aussehen kommt nach dem Stand", L, "        if let neuer = kopf.modus, neuer != modus {\n            modus = neuer\n            flaeche?.setze(neuer)\n        }\n", ""),
    ("Minute laeuft im Hintergrund weiter", L, "        minute.halte()\n", ""),
    ("Zeitzone beim Start im Hintergrund vergessen", L, "            kern.melde(.zeitzone)\n            return", "            return"),
    ("nach Nochmal versuchen zaehlt der alte Fehler", L, "        ohneLaden = 0\n        ohneBild = 0\n        gestorben = []", "        gestorben = []"),
    ("Bitte um Zeit bleibt offen", L, "        kern.empfange(text)\n        kern.wennFertig { [zeit] in\n            zeit.lasse(halt)\n        }", "        kern.empfange(text)"),
    ("Zeit wird beim Verlassen nie beendet", L, "        kern.geheInDenHintergrund()\n        kern.wennFertig { [zeit] in\n            zeit.lasse(halt)\n        }", "        kern.geheInDenHintergrund()\n        _ = halt"),
    ("Ablauf beendet die Bitte nicht", H, "        melde(\"Zeit im Hintergrund abgelaufen, \\(offene.count) offen\")\n        beende()", "        melde(\"Zeit im Hintergrund abgelaufen, \\(offene.count) offen\")"),
    ("alter Ablauf beendet die neue Bitte", H, "guard diese == runde, !schonAbgelaufen else", "guard !schonAbgelaufen else"),
    ("jede Nachricht eine eigene Bitte", H, "        if laufende == nil {\n            bitte()\n        }", "        bitte()"),
    ("Zeit zaehlt auch im Hintergrund", U, "seit = zaehlt ? uhr.sekunden : nil", "seit = uhr.sekunden"),
    ("Stillstand der App gilt als Haengen", U, "if uhr.sekunden - faellig > Self.stillstand {", "if false {"),
    ("alter Wecker klingelt mit", U, "        guard nummer == wecker else {\n            return\n        }\n        if uhr", "        if uhr"),
    ("Mail zaehlt als gesendet", T, "        default:\n            return .anderesZiel", "        default:\n            return .gesendet(mit: .nachrichten, ausEnde: ausEnde)"),
    ("In Dateien sichern zaehlt als anderes Ziel", T, "            return .nurGesichert", "            return .anderesZiel"),
    ("abgebrochenes Ziel beendet das Teilen", T, "        if !rueckmeldung.fertig, rueckmeldung.menueNochDa {\n            return\n        }\n", ""),
    ("abgebrochener Lauf oeffnet das Menue", T, "guard dieser == lauf, zustand == .baut else", "guard zustand == .baut else"),
    ("Menue geht im Hintergrund auf", T, "        if istVorne {\n            oeffne(dateien)", "        if true {\n            oeffne(dateien)"),
    ("Fehler beim Senden zaehlt als gesendet", T, "        if rueckmeldung.fehler {\n            return .kaputt\n        }\n", ""),
    ("Webansicht darf ueberall hin", Q, 'return adresse.path == "/index.html"', "return true"),
    ("jede Datei ist zu haben", Q, "        return Self.kennung(pfad).flatMap(foto).map", "        if let alles = lies(String(pfad.dropFirst())) { return Datei(inhalt: alles, art: \"text/plain\") }\n        return Self.kennung(pfad).flatMap(foto).map"),
    ("fremder Rechner", Q, "adresse.scheme == schema && adresse.host == rechner && ", "adresse.scheme == schema && "),
    ("alte Seite aus dem Zwischenspeicher", Q, '"Cache-Control": "no-store"', '"Cache-Control": "max-age=9999"'),
    ("schwebende Tastatur schiebt", Q, "tastatur.width > 0, tastatur.maxY >= ansicht.maxY - 1 else", "tastatur.width > 0 else"),
    ("Aufraeumen nimmt das eben gewaehlte Foto mit", F, "let behalten = frische.union(behalte.map { [$0] } ?? [])", "let behalten = Set(behalte.map { [$0] } ?? [])"),
    ("Aufraeumen nimmt das geltende Foto mit", F, "let behalten = frische.union(behalte.map { [$0] } ?? [])", "let behalten = frische"),
    ("Notseite schickt immer daten", N, "rohdateien = istUnlesbar()", "rohdateien = false"),
    ("Notseite versucht das andere nicht", N, 'case "falsche_phase" where !schonGewechselt:', 'case "falsche_phase" where false:'),
    ("Notseite schickt zweimal", N, "        guard darfSenden else {\n            return\n        }\n", ""),
    ("aus_ende vergessen", A, "teilablauf.teile(ausEnde: ausEnde)", "teilablauf.teile(ausEnde: false)"),
    ("Kern nie mit den Dateien verbunden", A, "        dateibau.verbinde(kern)\n", ""),
    ("Datei auch ohne Zuckerwerte", D, "guard let werte, let kern else {", "let werte = werte ?? []\n        guard let kern else {"),
    ("Datei nicht ab Testbeginn", D, "quelle.sensorwerte(ab: beginn.datum)", "quelle.sensorwerte(ab: Date(timeIntervalSince1970: 0))"),
    ("abgebrochener Lauf baut weiter", D, "        guard dieser == lauf else {\n            return\n        }\n        guard let werte", "        guard let werte"),
    ("langsamer Speicher haelt fuer immer auf", D, "        stelleWecker(dieser)\n        quelle", "        quelle"),
    ("angehaltene App gilt als langsamer Speicher", D, "if self.uhr.sekunden - faellig > 2 {", "if false {"),
    ("nur eine der zwei Dateien geschrieben", D, "                Rohdateien.leere(ordner)\n                return nil", "                continue"),
    ("Startprotokoll fehlt", D, "startprotokoll: quelle.startzeilen() + ", "startprotokoll: "),
    ("Durchgaenge fehlen", D, "durchgaenge: tage.zeilen,", "durchgaenge: [],"),
    ("unlesbarer Tag wird verschwiegen", G, "                unlesbar.append(name)\n", ""),
    ("fremde Datei zaehlt als Tag", G, 'where name.hasSuffix(".txt") && Tag(text: String(name.dropLast(4))) != nil', 'where name.hasSuffix(".txt")'),
    ("Tage durcheinander", G, "for name in da.sorted()", "for name in da.sorted().reversed()"),
    ("Pruefbau gibt sich als Testfassung aus", W, 'return "Prüfbau"', 'return "Testfassung"'),
    ("iOS ohne letzte Stelle", W, 'version.patchVersion == 0 ? anfang : anfang + ".\\(version.patchVersion)"', "anfang"),
    ("Waechter-Schalter bucht trotzdem", P, '                felder["auftrag"] = "stand_holen"\n', ""),
    ("Waechter-Antwort sieht nach vollem Speicher aus", P, '            antwort["was"] = "waechter: nur im Prüfbau"\n', ""),
    ("jede Suche gilt als abgelaufen", P, "guard let seit, seit == abgelaufen else", "guard let seit, abgelaufen != nil else"),
    ("andere Version bleibt die alte", E, '        inhalt["version"] = 2\n', ""),
    ("alle vier statt nur der neueste", E, '        case 1: Kaputtes.mache("protokoll", in: platte)\n', '        case 1: ["protokoll", "protokoll-1", "protokoll-2", "protokoll-3"].forEach { Kaputtes.mache($0, in: platte) }\n'),
    ("altes Foto bleibt liegen", A, "            fotos.loesche(kennung)\n", "            _ = kennung\n"),
    ("Wunsch ueberholt die Antwort", P, "let faellig = max(wartende.last?.faellig ?? jetzt, jetzt + (istAntwort ? verzoegerung : 0))\n        guard faellig > jetzt || !wartende.isEmpty else", "let faellig = jetzt + (istAntwort ? verzoegerung : 0)\n        guard faellig > jetzt else"),
    ("auch die Eingabe laesst sich nicht sichern", P, "        guard name == Self.entwurf else {\n            try platte.schreibe(inhalt, in: name)\n            return\n        }\n", ""),
    ("zweites Nachfragen zaehlt als Start von WebKit", S, "if um[schritt] == nil {", "if true {"),
    ("neue Seite erbt die alten Zeiten", L, "            messung.start = Startzeiten()\n", ""),
    ("jede Seite nennt den App-Start", L, "messung.gebauteSeiten == 1 ? uhr.prozessbeginn : nil", "uhr.prozessbeginn"),
    ("Startzeiten fehlen im Startprotokoll", L, "            melde(messung.startzeile)\n", ""),
    ("weggeworfene Seite verfaelscht die Zeiten", L, "        if nummer == seite {\n            messung.start.merke", "        if true {\n            messung.start.merke"),
    ("Drehbuch zaehlt das Laden als Warten", DR, "&aufDieSeiteGewartet, Self.geduldMitDerSeite", "&gewartet, Self.geduld"),
    ("unlesbare Rohdatei fehlt ohne ein Wort", T, "                fehlen.append(\"\\(name): \\(fehler.art == .gesperrt", "                _ = (\"\\(name): \\(fehler.art == .gesperrt"),
    ("unlesbare Rohdatei geht als leere mit", T, "            switch platte.lies(name) {", "            switch platte.lies(name) == .fehlt ? Lesung.fehlt : .inhalt((try? Data(contentsOf: ordner.appendingPathComponent(name))) ?? Data()) {"),
    ("Foto mit halber Marke zaehlt", MA, "sechs[5] == \"b\", ", ""),
    ("Marke nur mit den Farben des Rechners", MA, "if gruen > rot + klar, gruen > blau + klar {", "if gruen > 200, rot < 80, blau < 60 {"),
    ("Drehbuch verlangt den Titel nicht", DR, "felder[\"titel\"] = teile.count > 1 ? teile[1] : nil", "felder[\"titel\"] = nil"),
    ("jedes Nachfragen verlaengert die Zeit fuer den Kern", L, "if ladenummer == nummer, zustand == .wartetAufAntwort || zustand == .wartetAufBild {", "if ladenummer == nummer, zustand == .wartetAufBild {"),
    ("Nachfragen verlaengert die Zeit bis zum Bild", L, "if ladenummer == nummer, zustand == .wartetAufAntwort || zustand == .wartetAufBild {", "if ladenummer == nummer, zustand == .wartetAufAntwort {"),
    ("Stoerung beginnt nie", DR, "                    self.buehne?.tue(\"stoere\")\n", ""),
    ("Messung geht verloren", DR, "                self.messungen.append(antwort)\n", ""),
    ("Drehbuch wartet nicht auf die neue Seite", DR, "buehne.gebauteSeiten >= verlangt ?? 0", "true"),
    ("Wahl beim Start wirkt immer wieder", E, "            zettel.setze(0, name)\n            return zahl", "            return zahl"),
]


def main():
    if "--stellen" in sys.argv:
        for name, datei, alt, _ in FEHLER:
            mal = (HIER / "Mitlauf/Test" / datei).read_text(encoding="utf-8").count(alt)
            if mal != 1:
                print(f"{mal}-mal in {datei}: {name}")
        print(f"{len(FEHLER)} Fehler nachgesehen")
        return
    nur = next((a for a in sys.argv[1:] if not a.startswith("--")), "")
    teil, von = map(int, next((a[7:] for a in sys.argv[1:] if a.startswith("--teil=")), "1/1").split("/"))
    liste = [f for i, f in enumerate(FEHLER) if nur.lower() in f[0].lower() and i % von == teil - 1]
    ziel = ZIEL.with_name(ZIEL.name + f"-{teil}")
    ziel.mkdir(parents=True, exist_ok=True)
    for ordner in ("huelle", "kern", "beispiele"):
        subprocess.run(["rsync", "-a", "--delete", "--exclude", ".build", f"{HIER.parent / ordner}/", f"{ziel / ordner}/"], check=True)
    umgebung = {**os.environ, "PRUEFBAU": "1", "LAEUFE": "400"}

    def teste():
        r = subprocess.run(["nice", "-n", "19", "swift", "test", "--scratch-path", "../.build", "-j", "8"], cwd=ziel / "huelle", env=umgebung, capture_output=True, text=True, timeout=500)
        return r.returncode, r.stdout + r.stderr

    code, aus = teste()
    if code:
        print("\n".join(z for z in aus.splitlines() if "error:" in z or "recorded an issue" in z)[:3000])
        raise SystemExit("Schon ohne Fehler rot")
    still = []
    for name, datei, alt, neu in liste:
        pfad = ziel / "huelle/Mitlauf/Test" / datei
        original = pfad.read_text(encoding="utf-8")
        if original.count(alt) != 1:
            still.append(f"{name}: Stelle {original.count(alt)}-mal in {datei}")
            print(f"STELLE FEHLT  {name}", flush=True)
            continue
        pfad.write_text(original.replace(alt, neu), encoding="utf-8")
        try:
            code, aus = teste()
        except subprocess.TimeoutExpired:
            code, aus = 1, "Test run haengt"
        gebaut = "Test run" in aus or "Fatal error" in aus or "crashed" in aus
        if code and gebaut:
            erste = next((z.strip() for z in aus.splitlines() if "recorded an issue" in z or "Fatal error" in z or z == "Test run haengt"), "")
            print(f"gefunden      {name}  <- {erste[:110]}", flush=True)
        else:
            still.append(name if gebaut else f"{name}: laesst sich nicht uebersetzen")
            print(f"{'UNBEMERKT' if gebaut else 'BAUT NICHT'}     {name}", flush=True)
        pfad.write_text(original, encoding="utf-8")
    print(f"{len(liste) - len(still)} von {len(liste)} gefunden")
    if still:
        print("\n".join("  " + s for s in still))
    sys.exit(bool(still))


main()
