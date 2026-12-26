"""Welche roten Tests darf der Ablauf einmal wiederholen? Nur die, bei denen XCTest die App nicht starten konnte (teste.sh).

python3 nochmal.py <Protokoll>   gibt je Test eine Zeile aus. Ausgang 0: Mehr war nicht rot. 3: Es war noch anderes rot, das bleibt rot.
python3 nochmal.py --probe       prueft nur die Auswahl

Der Fehler kommt aus `app.launch()`, bevor der Test etwas pruefen konnte. In Lauf 51912280125 lief die App da schon:
XCTest nannte beim Beenden selbst ihre Nummer (14002), hatte sie beim Starten aber nach drei Minuten nicht bekommen.
Kommt in demselben Test noch ein anderer Fehler dazu, wird er nicht wiederholt.
"""
import re
import sys

NUR_DAS = re.compile(r"^Application '[\w.]+' does not have a process ID$")


def lies(zeilen):
    """Je rotem Test, was ihm fehlte."""
    rot, liste = {}, False
    for zeile in zeilen:
        zeile = zeile.rstrip("\n")
        if m := re.search(r"error: -\[(?:\w+\.)?(\w+) (\w+)\] : (.*)$", zeile):
            rot.setdefault(f"{m[1]}/{m[2]}", []).append(m[3].strip())
        elif m := re.search(r"Test Case '-\[(?:\w+\.)?(\w+) (\w+)\]' failed", zeile):
            rot.setdefault(f"{m[1]}/{m[2]}", [])
        # Hier stehen auch die, bei denen die App oder das Testprogramm abstuerzte
        if zeile.startswith("Failing tests:"):
            liste = True
        elif liste and (m := re.match(r"\s+(\w+)\.(\w+)\(\)", zeile)):
            rot.setdefault(f"{m[1]}/{m[2]}", [])
        elif liste and not zeile.strip():
            liste = False
    return rot


def waehle(rot):
    return [test for test, fehler in rot.items() if fehler and all(NUR_DAS.match(f) for f in fehler)]


def probe():
    kopf = "/x/Simulatorfall.swift:51: error: -[Ziel.D2Tests {}] : {}"
    start, ende = "Application 'test.mitlauf.klein' does not have a process ID", "Test Case '-[Ziel.D2Tests {}]' failed (2.0 seconds)."
    def ein(*zeilen):
        rot = lies(zeilen)
        return waehle(rot), len(rot)
    assert ein(kopf.format("a", start), ende.format("a"), "Failing tests:", "\tD2Tests.a()") == (["D2Tests/a"], 1)
    assert ein(kopf.format("a", start), kopf.format("b", "XCTAssertEqual failed"), ende.format("a"), ende.format("b")) == (["D2Tests/a"], 2)
    assert ein(kopf.format("a", start), kopf.format("a", "XCTAssertEqual failed"), ende.format("a")) == ([], 1), "ein zweiter Fehler im selben Test"
    assert ein("Failing tests:", "\tD2Tests.a()") == ([], 1), "abgestuerzt"
    assert ein(kopf.format("a", "failed: " + start), ende.format("a")) == ([], 1), "aus einer Pruefung von uns"
    assert ein("Test Case '-[Ziel.D2Tests a]' passed (2.0 seconds).") == ([], 0)
    print("Auswahl zum Wiederholen stimmt")


if __name__ == "__main__":
    if "--probe" in sys.argv:
        probe()
        sys.exit()
    with open(sys.argv[1], encoding="utf-8", errors="replace") as datei:
        rot = lies(datei)
    wieder = waehle(rot)
    for test in wieder:
        print(test)
    sys.exit(0 if wieder and len(wieder) == len(rot) else 3)
