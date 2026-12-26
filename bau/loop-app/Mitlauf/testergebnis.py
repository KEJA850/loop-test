"""T7 und T9: Vergleicht einen Testlauf vom Mac mit der Liste, was herauskommen soll. Aufruf: testergebnis.py <Fassung> <junit.xml> <test.log> [--berichte <Ordner mit .ips>] [--nochmal <Datei>] [--zweiter <test.log>]
Mitlauf/erwartet-<Fassung>.txt, eine Zeile je Eintrag (pruef hat dieselben Tests wie test):
  rot Klasse/testName  Grund      muss scheitern
  muss Klasse 5                   so viele Fälle müssen gelaufen sein
  gruen Klasse/testName           muss mit „passed“ dastehen
Maßgeblich ist test.log, das Protokoll von Xcode selbst. junit.xml verschweigt abgestürzte Tests. Rot ist ein Test, wenn er scheitert, wenn er in Xcodes Liste „Failing tests:“ steht oder wenn er beginnt und nie endet, also abstürzt.
Loops Tests aus LoopKitTests warten manchmal nur 10 Sekunden, und der Rechner bei GitHub ist langsam. --nochmal schreibt höchstens fünf davon auf, die unerwartet rot und nicht abgestürzt sind. Der Ablauf lässt sie einzeln nochmal laufen und gibt das Protokoll mit --zweiter.
Für das Bündel LoopTests gilt das nie, denn dort liegen unsere eigenen Tests und alles, was unsere Patches berührt. Ein echter Fehler, der nur manchmal kommt, verschwände sonst.
Eine Ausnahme: AlertStoreTests (Lauf 51918994861). Diese Tests von Loop warten nur 1,5 Sekunden. Kommt die Antwort später, greift sie auf etwas zu, das der Test schon weggeräumt hat, und das Testprogramm stürzt ab. Unsere Patches ändern AlertStore nicht.
Auch dort nur, wenn jede Meldung „Exceeded timeout“ heißt oder jeder Absturzbericht von Loop auf AlertStoreTests.swift selbst zeigt (--berichte). Was wiederholt wurde und warum, steht im Ergebnis.
Eine andere Ausgabe kann die Zeile mit dem Ergebnis zerreißen (Lauf 51923143366). Dann sieht ein grüner Test aus wie abgestürzt. Er gilt nur als grün, wenn Xcode selbst seine Klasse grün abschließt, siehe gruene_klassen.
Bei original wird nur gezählt."""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import abstuerze

FALL = re.compile(r"Test Case '-\[(\w+)\.(\w+) (test\w*)\]' (started|passed|failed|skipped)")
MELDUNG = re.compile(r"error: -\[\w+\.(\w+) (test\w*)\] : (.*)")
HOECHSTENS, NUR_AUS, AUSNAHME = 5, "LoopKitTests", "AlertStoreTests"
ZU_LANGSAM = "Asynchronous wait failed: Exceeded timeout"


def gruene_klassen(text):
    """Alle Tests aus Klassen, die Xcode selbst mit „passed“ und „0 failures“ abschließt. Nur, wenn genau so viele begonnen haben, wie Xcode zählt, keiner übersprungen ist, das Testprogramm dazwischen nicht neu startete und der Test nur einmal begann."""
    aus = set()
    for m in re.finditer(r"^Test Suite '(\w+)' passed at .*\n\s+Executed (\d+) tests?, with 0 failures", text, re.M):
        anfang = text.rfind(f"Test Suite '{m[1]}' started at", 0, m.start())
        teil = text[max(anfang, 0):m.start()]
        begonnen = {f"{k}/{n}" for _, k, n, was in FALL.findall(teil) if was == "started" and k == m[1]}
        if anfang >= 0 and "Restarting after" not in teil and len(begonnen) == int(m[2]):
            aus |= {t for t in begonnen if text.count(f"{t.replace('/', ' ')}]' started") == 1}
    return aus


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
    for test in sorted(t for t in gruene_klassen(text) if ergebnis[t] == "abgestürzt"):
        ergebnis[test] = "passed"
        print(f"::notice::Die Zeile mit dem Ergebnis ist zerrissen, Xcode schließt die ganze Klasse aber grün ab: {test}")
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


def meldungen(bericht, text):
    """Alles, was zu einem gescheiterten Test dasteht, im Bericht und im Protokoll"""
    aus = {}
    for c in ET.parse(bericht).iter("testcase") if bericht.is_file() else ():
        for f in c.findall("failure"):
            aus.setdefault(f"{c.get('classname', '').split('.')[-1]}/{c.get('name').removesuffix('()')}", []).append(f.get("message") or f.text or "")
    for klasse, name, was in MELDUNG.findall(text):
        aus.setdefault(f"{klasse}/{name}", []).append(was)
    return aus


def warum_nochmal(test, was, buendel, gesagt, ordner):
    """Der Grund, warum dieser Test noch einmal laufen darf. Leer heißt: darf er nicht."""
    if buendel == NUR_AUS and was == "failed":
        return f"Test von Loop aus {NUR_AUS}"
    if test.split("/")[0] != AUSNAHME:
        return ""
    if was == "failed" and gesagt and all(ZU_LANGSAM in m for m in gesagt):
        return "Test von Loop, wartet nur 1,5 Sekunden, der Rechner war zu langsam"
    stellen = abstuerze.stellen(ordner) if ordner else []
    if was == "abgestürzt" and stellen and all(s.split(":")[0] == f"{AUSNAHME}.swift" for s in stellen):
        return f"Test von Loop, der Absturz liegt im Test selbst ({stellen[0]})"
    return ""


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
    gesagt = meldungen(bericht, text)
    gruende = {t: warum_nochmal(t, ergebnis[t], buendel.get(t), gesagt.get(t, []), wert("--berichte")) for t in unerwartet}
    darf_nochmal = {t for t, g in gruende.items() if g}
    if wert("--zweiter"):
        zweites = lies_protokoll(Path(wert("--zweiter")))[0]
        wackelig = {t for t in darf_nochmal if zweites.get(t) == "passed"}
        for t in sorted(darf_nochmal):
            print(f"::warning::Einmal wiederholt: {t}, beim zweiten Mal {'grün' if t in wackelig else 'wieder rot'}. Grund: {gruende[t]}")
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
