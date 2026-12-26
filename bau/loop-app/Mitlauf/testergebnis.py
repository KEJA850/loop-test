"""T7 und T9: Vergleicht einen Testlauf vom Mac mit der Liste, was herauskommen soll. Aufruf: testergebnis.py <Fassung> <junit.xml> <test.log> [--berichte <Ordner mit .ips>] [--nochmal <Datei>] [--zweiter <test.log>]
Mitlauf/erwartet-<Fassung>.txt, eine Zeile je Eintrag (pruef hat dieselben Tests wie test):
  rot Klasse/testName  Grund      muss scheitern
  muss Klasse 5                   so viele Fälle müssen gelaufen sein
  gruen Klasse/testName           muss mit „passed“ dastehen
Maßgeblich ist test.log, das Protokoll von Xcode selbst. junit.xml verschweigt abgestürzte Tests. Rot ist ein Test, wenn er scheitert, wenn er in Xcodes Liste „Failing tests:“ steht oder wenn er beginnt und nie endet, also abstürzt.
Nochmal: Viele von Loops Tests warten nur 1,5 oder 10 Sekunden, und der Mac bei GitHub hängt manchmal. --nochmal schreibt auf, welche einmal einzeln nachlaufen dürfen, --zweiter nimmt das zweite Protokoll dazu. Dafür muss alles davon stimmen:
  - Der Test steht in einer Datei von Loop aus LoopTests oder LoopKitTests, die unsere Patches nicht ändern. Unsere eigenen Tests laufen nie nach.
  - Seine Datei nennt nichts, was in einer von uns geänderten Datei steht. Das liest dieses Skript jedes Mal selbst aus patches/ ab. Dazu nie, was in NIE steht: alles, was Insulin ausrechnet.
  - Jede Meldung zu ihm heißt „Exceeded timeout“. Oder er stürzte ab, weil die zu späte Antwort eines anderen Tests derselben Datei noch kam. Dann muss jeder Absturzbericht von Loop in eine Testdatei zeigen, in der ein Test zu lange wartete.
  - Es sind höchstens fünf. Sind es mehr, läuft keiner nach.
Ist er beim zweiten Mal rot, bleibt er rot. Jeder steht mit Grund im Ergebnis.
Eine andere Ausgabe kann die Zeile mit dem Ergebnis zerreißen (Lauf 51923143366). Dann sieht ein grüner Test aus wie abgestürzt. Er gilt nur als grün, wenn Xcode selbst seine Klasse grün abschließt, siehe gruene_klassen.
Bei original wird nur gezählt."""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import abstuerze

FALL = re.compile(r"Test Case '-\[(\w+)\.(\w+) (test\w*)\]' (started|passed|failed|skipped)")
MELDUNG = re.compile(r"error: -\[\w+\.(\w+) (test\w*)\] : (.*)")
HOECHSTENS, ORTE = 5, {"LoopTests": "Loop/LoopTests", "LoopKitTests": "LoopKit/LoopKitTests"}
NIE = ("LoopDataManager", "DeviceDataManager", "DoseEnactor", "DoseMath", "LoopAlgorithm", "LoopMath", "InsulinMath", "SimpleBolus", "BolusEntry", "ManualEntryDose", "AlertManager", "UserNotificationAlertScheduler")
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


def von_uns_geaendert():
    """(Dateien, die unsere Patches ändern, alle Namen, die darin stehen, auch die von geänderten Tests). Ohne Patches gibt es nichts abzulesen, dann darf auch nichts nachlaufen."""
    dateien = {d for p in Path("patches").glob("*.patch") for d in re.findall(r"^diff --git a/\S+ b/(\S+)", p.read_text(encoding="utf-8", errors="replace"), re.M)}
    namen = {Path(d).stem.split("+")[0] for d in dateien if d.endswith(".swift")}
    for d in dateien:
        if d.endswith(".swift") and Path(d).is_file():
            namen |= set(re.findall(r"^\s*(?:@\w+ )*(?:\w+ )*(?:class|struct|enum|protocol|actor) (\w+)", Path(d).read_text(encoding="utf-8", errors="replace"), re.M))
    return dateien, namen


def testdatei(klasse, buendel, geaendert, namen):
    """Die Datei von Loop, in der diese Testklasse steht, wenn ihre Tests nachlaufen dürfen. Sonst None."""
    if not geaendert or buendel not in ORTE or klasse.startswith(NIE):
        return None
    for p in sorted(Path(ORTE[buendel]).rglob("*.swift")):
        inhalt = p.read_text(encoding="utf-8", errors="replace")
        if re.search(rf"^(?:@?\w+ )*class {klasse}\b", inhalt, re.M):
            return None if namen & set(re.findall(r"\w+", inhalt)) else p
    return None


def gruende_nochmal(unerwartet, ergebnis, buendel, gesagt, ordner):
    """Welche Tests noch einmal laufen dürfen, und warum. Die Bedingungen stehen ganz oben."""
    geaendert, namen = von_uns_geaendert()
    orte = {t: p.name for t in unerwartet if (p := testdatei(t.split("/")[0], buendel.get(t), geaendert, namen))}
    zu_spaet = {t for t in orte if gesagt.get(t) and all(ZU_LANGSAM in m for m in gesagt[t])}
    dateien = {orte[t] for t in zu_spaet}
    aus = {t: "Loops eigener Test, er wartete zu kurz, der Rechner war zu langsam" for t in zu_spaet if ergebnis[t] == "failed"}
    stellen = abstuerze.stellen(ordner) if ordner else []
    if stellen and {s.split(":")[0] for s in stellen} <= dateien:
        for t in orte:
            hier = [s for s in stellen if s.split(":")[0] == orte[t]]
            if ergebnis[t] == "abgestürzt" and hier:
                aus[t] = f"Loops eigener Test, eine zu späte Antwort kam erst nach dem Aufräumen, Absturz im Test selbst ({hier[0]})"
    return aus if len(aus) <= HOECHSTENS else {}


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
    gruende = gruende_nochmal(unerwartet, ergebnis, buendel, gesagt, wert("--berichte"))
    darf_nochmal = set(gruende)
    if wert("--zweiter"):
        zweites = lies_protokoll(Path(wert("--zweiter")))[0]
        wackelig = {t for t in darf_nochmal if zweites.get(t) == "passed"}
        for t in sorted(darf_nochmal):
            print(f"::warning::Einmal wiederholt: {t}, beim zweiten Mal {'grün' if t in wackelig else 'wieder rot'}. Grund: {gruende[t]}")
        unerwartet -= wackelig
    if wert("--nochmal"):
        Path(wert("--nochmal")).write_text("".join(f"{buendel[t]}/{t}\n" for t in sorted(darf_nochmal)), encoding="utf-8", newline="\n")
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
