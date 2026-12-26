"""T7 und T9: Vergleicht einen Testlauf vom Mac mit der Liste, was herauskommen soll. Aufruf: testergebnis.py <Fassung> <junit.xml> <test.log> [--nochmal <Datei>] [--zweiter <test.log>]
Mitlauf/erwartet-<Fassung>.txt, eine Zeile je Eintrag (pruef hat dieselben Tests wie test):
  rot Klasse/testName  Grund      muss scheitern
  muss Klasse 5                   so viele Fälle müssen gelaufen sein
  gruen Klasse/testName           muss mit „passed“ dastehen
Maßgeblich ist test.log, das Protokoll von Xcode selbst. junit.xml verschweigt abgestürzte Tests. Rot ist ein Test, wenn er scheitert, wenn er in Xcodes Liste „Failing tests:“ steht oder wenn er beginnt und nie endet, also abstürzt.
Loops Tests aus LoopKitTests warten manchmal nur 10 Sekunden, und der Rechner bei GitHub ist langsam. --nochmal schreibt höchstens fünf davon auf, die unerwartet rot und nicht abgestürzt sind. Der Ablauf lässt sie einzeln nochmal laufen und gibt das Protokoll mit --zweiter.
Für das Bündel LoopTests gilt das nie: Dort liegen unsere eigenen Tests und alles, was unsere Patches berührt. Ein echter Fehler, der nur manchmal kommt, verschwände sonst.
Bei original wird nur gezählt."""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

FALL = re.compile(r"Test Case '-\[(\w+)\.(\w+) (test\w*)\]' (started|passed|failed|skipped)")
HOECHSTENS, NUR_AUS = 5, "LoopKitTests"


def lies_protokoll(p):
    """(Ergebnis je Test, Bündel je Test, ist Xcode fertig geworden)"""
    text = p.read_text(encoding="utf-8", errors="replace") if p.is_file() else ""
    ergebnis, buendel = {}, {}
    for b, klasse, name, was in FALL.findall(text):
        test = f"{klasse}/{name}"
        buendel[test] = b
        if was == "started":
            ergebnis.setdefault(test, "abgestürzt")      # bis das Ergebnis kommt. Einmal abgestürzt und beim Neustart grün zählt weiter unten trotzdem
        elif ergebnis.get(test) != "failed":
            ergebnis[test] = was
    for liste in re.findall(r"^Failing tests:\n((?:[ \t]+\S.*\n)+)", text, re.M):
        for klasse, name in re.findall(r"^\s+(\w+)\.(test\w*)", liste, re.M):
            if ergebnis.get(f"{klasse}/{name}") != "failed":
                ergebnis[f"{klasse}/{name}"] = "abgestürzt"
    return ergebnis, buendel, "** TEST EXECUTE " in text


def lies_bericht(p):
    if not p.is_file():
        return {}
    faelle = ET.parse(p).iter("testcase")
    return {f"{c.get('classname', '').split('.')[-1]}/{c.get('name').removesuffix('()')}": "failed" if c.find("failure") is not None or c.find("error") is not None else "skipped" if c.find("skipped") is not None else "passed" for c in faelle}


def lies_liste(fassung):
    p = Path(__file__).with_name(f"erwartet-{'test' if fassung == 'pruef' else fassung}.txt")
    rot, zahl, gruen, weg = set(), {}, set(), []
    for z in p.read_text(encoding="utf-8").splitlines():
        w = z.split()
        if not w or w[0].startswith("#"):
            continue
        if w[0] == "rot" and len(w) > 2:
            rot.add(w[1])
        elif w[0] == "muss" and len(w) == 3:
            zahl[w[1]] = int(w[2])
        elif w[0] == "gruen" and len(w) == 2:
            gruen.add(w[1])
        else:
            weg.append(f"{p.name}: unlesbar oder ohne Grund: {z}")
    return rot, zahl, gruen, weg


def main():
    args = sys.argv[1:]
    def wert(name): return args[args.index(name) + 1] if name in args else None
    fassung, bericht, protokoll = args[0], Path(args[1]), Path(args[2])
    ergebnis, buendel, fertig = lies_protokoll(protokoll)
    # Mischt sich eine andere Meldung in die Zeile, fehlt das Ergebnis im Protokoll. Steht der Test dann im Bericht und nicht in Xcodes Liste der gescheiterten, gilt der Bericht
    text = protokoll.read_text(encoding="utf-8", errors="replace") if protokoll.is_file() else ""
    for test, was in lies_bericht(bericht).items():
        klasse, name = test.split("/")
        if was == "failed" or test not in ergebnis or ergebnis[test] == "abgestürzt" and not re.search(rf"^\s+{klasse}\.{name}\b", text, re.M):
            ergebnis[test] = was
    if not ergebnis:
        sys.exit("::error::Kein einziger Test im Protokoll, vermutlich ließ sich etwas nicht übersetzen")
    rot = {t for t, was in ergebnis.items() if was in ("failed", "abgestürzt")}
    print(f"{len(ergebnis)} Tests, {len(rot)} rot, davon {sum(was == 'abgestürzt' for was in ergebnis.values())} abgestürzt")
    for t in sorted(rot):
        print(f"  {ergebnis[t].replace('failed', 'rot')}: {t}")
    if fassung == "original":
        sys.exit(0)

    soll_rot, zahl, gruen, weg = lies_liste(fassung)
    unerwartet = rot - soll_rot
    darf_nochmal = {t for t in unerwartet if buendel.get(t) == NUR_AUS and ergebnis[t] == "failed"}
    if wert("--zweiter"):
        zweites = lies_protokoll(Path(wert("--zweiter")))[0]
        wackelig = {t for t in darf_nochmal if zweites.get(t) == "passed"}
        for t in sorted(wackelig):
            print(f"::warning::{t} war zuerst rot und beim zweiten Mal grün, das ist ein Test von Loop selbst")
        unerwartet -= wackelig
    if wert("--nochmal"):
        noch = sorted(darf_nochmal)
        Path(wert("--nochmal")).write_text("".join(f"{buendel[t]}/{t}\n" for t in noch) if len(noch) <= HOECHSTENS else "", encoding="utf-8", newline="\n")
    if not fertig:
        weg.append("Das Protokoll hört mittendrin auf, Xcode ist nicht fertig geworden")
    for klasse, n in zahl.items():
        ist = sum(t.startswith(klasse + "/") for t in ergebnis)
        if ist != n:
            weg.append(f"{klasse}: {ist} Fälle gelaufen, erwartet {n}")
    weg += [f"{'ist abgestürzt' if ergebnis[t] == 'abgestürzt' else 'scheitert'}, steht nicht auf der Liste: {t}" for t in sorted(unerwartet)]
    weg += [f"sollte scheitern, ist aber grün oder fehlt: {t}" for t in sorted(soll_rot - rot)]
    weg += [f"muss grün sein, {'wurde übersprungen' if ergebnis.get(t) == 'skipped' else 'lief gar nicht'}: {t}" for t in sorted(gruen - rot) if ergebnis.get(t) != "passed"]
    for w in weg:
        print(f"::error::{w}")
    if not weg:
        print("Der Testlauf ist so ausgegangen wie verlangt")
    sys.exit(bool(weg))


if __name__ == "__main__":
    main()
