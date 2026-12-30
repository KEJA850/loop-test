"""Verdreht jede Regel einmal und sieht nach, ob ein Test rot wird. Läuft unter Linux: python3 pruefung/absichtlich.py [Nummer,Nummer]

Arbeitet in einem eigenen Bauordner, an den Dateien hier ändert sich nichts."""
import os
import subprocess
import sys
from pathlib import Path

PROBE = Path(__file__).resolve().parent.parent
BAU = Path(os.environ.get("FINGERPROBE_BAU", Path.home() / "fingerprobe-bau")) / "absichtlich"
R, K, M, B = (f"App/{n}.swift" for n in ("Fingerregel", "Fingerknopf", "Meldebuch", "Buehne"))

# (Datei, alt, neu). `alt` steht genau einmal da.
FEHLER = [
    (R, "spielraum = 10.0", "spielraum = 11.0"),
    (R, "!(spur.gewandert > Self.spielraum)", "spur.gewandert <= Self.spielraum"),
    (R, "return drauf || nah ?", "return drauf ?"),
    (R, "return drauf || nah ?", "return drauf && nah ?"),
    (R, "return drauf && nah ? .zaehlt(\"weggenommen\")", "return drauf ? .zaehlt(\"weggenommen\")"),
    (R, "return drauf && nah ? .zaehlt(\"weggenommen\")", "return nah ? .zaehlt(\"weggenommen\")"),
    (R, "            guard ende == .losgelassen else { return .zaehltNicht(\"weggenommen\") }\n", ""),
    (R, "            guard sichtbar else { return .zaehltNicht(\"verdeckt oder grau\") }\n            guard drauf", "            guard drauf"),
    (R, "guard drauf, !spur.warDaneben else", "guard drauf else"),
    (R, "guard drauf, !spur.warDaneben else", "guard !spur.warDaneben else"),
    (R, "return ruht(spur.aufgesetzt) ?", "return false ?"),
    (R, "guard let moment else { return true }", "guard let moment else { return false }"),
    (R, "return !(moment >= ruhtBis)", "return moment < ruhtBis"),
    (R, "return !(moment >= ruhtBis)", "return !(moment > ruhtBis)"),
    (R, "        guard sichtbar else { return .zaehltNicht(\"verdeckt oder grau\") }\n        return strenge", "        return strenge"),
    (R, "return strenge == .streng && ruht(jetzt)", "return ruht(jetzt)"),
    (R, "return jetzt - max(0, alter)", "return stempel"),
    (R, "return jetzt - max(0, alter)", "return jetzt"),
    (R, "return jetzt - max(0, alter)", "return jetzt - alter"),
    (R, "alter > -0.1, stempel >= 0", "stempel >= 0"),
    (R, "alter > -0.1, stempel >= 0", "alter > -0.1"),
    (R, "        for stelle in liegend.indices { zaehle(stelle) }\n", ""),
    (R, "        guard !liegend[stelle].gezaehlt else { return }\n", ""),
    (K, "        isMultipleTouchEnabled = true\n", ""),
    (K, "        if urteil.ja { tue() }\n        empfaenger?.geendet(self, finger, urteil)\n", "        empfaenger?.geendet(self, finger, urteil)\n        if urteil.ja { tue() }\n"),
    (K, "drauf: lieger.flaeche.contains(lieger.ort)", "drauf: lieger.flaeche.contains(lieger.beginn)"),
    (K, "drauf: lieger.flaeche.contains(lieger.ort)", "drauf: convert(bounds, to: nil).contains(lieger.ort)"),
    (K, "let sichtbar = istFrei && liegtObenauf(lieger.ort)", "let sichtbar = istFrei"),
    (K, "let sichtbar = istFrei && liegtObenauf(lieger.ort)", "let sichtbar = liegtObenauf(lieger.ort)"),
    (K, "guard window == nil else { return }", "guard false else { return }"),
    (K, "liegend.removeValue(forKey: kennung)", "liegend[kennung]"),
    (K, "if ende == .losgelassen { merke(finger, kennung) }", ""),
    (K, "        lieger.spur.warDaneben = lieger.spur.warDaneben || neuDaneben\n", "        lieger.spur.warDaneben = neuDaneben\n"),
    (K, "max(lieger.spur.gewandert, (x * x + y * y).squareRoot())", "(x * x + y * y).squareRoot()"),
    (K, "hoeher > 0 || (hoeher == 0 && stelle > eigenes)", "hoeher > 0"),
    (K, "hoeher > 0 || (hoeher == 0 && stelle > eigenes)", "true"),
    (K, "return anderes.hitTest(anderes.convert(ort, from: window), with: nil) != nil", "return true"),
    (K, "getroffen === self || getroffen.isDescendant(of: self) else { return false }", "getroffen !== window else { return false }"),
    (K, "sichtbar: istFrei && liegtObenauf(mitte)", "sichtbar: istFrei"),
    (K, "sichtbar: istFrei && liegtObenauf(mitte)", "sichtbar: liegtObenauf(mitte)"),
    (K, "guard regel.strenge == .nachsichtig, liegtEiner, gestureRecognizer", "guard liegtEiner, gestureRecognizer"),
    (K, "guard regel.strenge == .nachsichtig, liegtEiner, gestureRecognizer", "guard regel.strenge == .nachsichtig, gestureRecognizer"),
    (K, "knopf.regel.strenge == .nachsichtig { return false }", "knopf.regel.strenge == .streng { return false }"),
    (K, "        delaysContentTouches = false\n", ""),
    (K, "aufgesetzt: um)", "aufgesetzt: uhr.moment(uhr.wachzeit()))"),
    (M, "einer.ende == \"los\" && einer.dort || alle", "einer.ende == \"los\" || alle"),
    (M, "einer.ende == \"los\" && einer.dort || alle", "einer.dort || alle"),
    (M, " && $0.auf < einer.bis ?? .infinity }", " }"),
    (M, " || alle.contains { $0.auf > einer.auf && $0.auf < einer.bis ?? .infinity }", ""),
    (M, "guard !liegt, stille > 0.4,", "guard !liegt,"),
    (M, "guard !liegt, stille > 0.4,", "guard stille > 0.4,"),
    (M, "        zeichenAb = runde.beruehrungen.count\n", ""),
    (M, "runde.beruehrungen[stelle].dort = flaeche.contains(finger.location(in: nil))", "runde.beruehrungen[stelle].dort = true"),
    (M, "        for nummer in offen.keys.sorted() { schreibe(\"Finger \\(nummer): iOS meldete kein Ende\") }\n        offen = [:]\n", ""),
    (M, "        guard offen[nummer] == nil else { return }\n", ""),
    (M, "runde.lagDabei = liegt", "runde.lagDabei = false"),
    (M, "runde.steht = true", "runde.steht = false"),
    (B, "case .flaecheWeg: knopf.removeFromSuperview()", "case .flaecheWeg: break"),
    (B, "ausgeloest = true\n        spaeter(Self.danach)", "spaeter(Self.danach)"),
    (B, "        buch.bedeckt = false\n", ""),
    (B, "            geschehe()\n            buch.bedeckt = true\n", "            buch.bedeckt = true\n"),
    (B, "        decke?.isHidden = true\n", ""),
    (B, "knopf.regel.ruhtBis = uhr.laufzeit() + 1.5", "knopf.regel.ruhtBis = nil"),
]
UMGEBUNG = os.environ | {"NO_COLOR": "1"}


def teste(ziel, filter):
    try:
        r = subprocess.run(["nice", "-n", "19", "swift", "test", "-j", "2", "--scratch-path", str(BAU / "swift"), "--filter", filter], cwd=ziel, env=UMGEBUNG, capture_output=True, text=True, errors="replace", timeout=300)
    except subprocess.TimeoutExpired as zu_lange:
        return f"rot: hängt seit {zu_lange.timeout} s"
    aus = r.stdout + r.stderr
    if r.returncode == 0:
        return "GRÜN"
    rot = sorted({z.split("error: ")[1].split(" :")[0] for z in aus.split("\n") if "error: " in z and " : " in z and "Tests.swift:" in z})
    # Ein Test, der auf etwas wartet, was nie kommt, wirft. Dann steht bei der Fehlerzeile keine Datei.
    rot = rot or sorted({z.split("'")[1] for z in aus.split("\n") if z.startswith("Test Case '") and "' failed" in z})
    return "rot: " + ", ".join(rot[:3]) if rot else "BAUT NICHT: " + next((z[-160:] for z in aus.split("\n") if "error:" in z), "?")


def main():
    nur = {int(n) for n in sys.argv[1].split(",")} if len(sys.argv) > 1 else None
    offen, ziel = [], BAU / "quelle"
    ziel.mkdir(parents=True, exist_ok=True)
    for nummer, (datei, richtig, falsch) in enumerate(FEHLER, start=1):
        if nur and nummer not in nur:
            continue
        subprocess.run(["rsync", "-a", "--delete", f"{PROBE}/", f"{ziel}/"], check=True)
        quelle = ziel / datei
        inhalt = quelle.read_text(encoding="utf-8")
        if inhalt.count(richtig) != 1:
            ergebnis = f"STEHT {inhalt.count(richtig)} MAL DA"
        else:
            quelle.write_text(inhalt.replace(richtig, falsch), encoding="utf-8")
            ergebnis = "GRÜN" if datei == B else teste(ziel, "KnopfTests.KnopfTests")
            if ergebnis == "GRÜN":
                ergebnis = teste(ziel, "KnopfTests.BuehneTests")
        if not ergebnis.startswith("rot"):
            offen.append(nummer)
        print(f"{nummer:3} {Path(datei).stem} {ergebnis}" + ("" if ergebnis.startswith("rot") else f"   {richtig.strip()[:80]!r}"), flush=True)
    print(f"fertig, {len(FEHLER)} absichtliche Fehler, unbemerkt oder kaputt: {offen}")


if __name__ == "__main__":
    main()
