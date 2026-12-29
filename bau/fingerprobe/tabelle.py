"""Macht aus dem Protokoll der Tests eine Tabelle für die Zusammenfassung des Laufs.

python3 tabelle.py <Protokoll>    python3 tabelle.py --probe
"""
import re
import sys


def tabelle(zeilen):
    tests, ergebnisse, werkzeug = {}, [], []
    for zeile in zeilen:
        zeile = zeile.rstrip("\n")
        if m := re.search(r"Test Case '-\[\S+ (\w+)\]' (passed|failed|skipped) \(([\d.]+) seconds\)", zeile):
            tests[m[1]] = (m[2], m[3])
        elif m := re.search(r"FP-ERGEBNIS\|(.*)$", zeile):
            ergebnisse.append(m[1].split("|"))
        elif m := re.search(r"FP-(?:WERKZEUG|WEG) (.*)$", zeile):
            werkzeug.append(m[1])
    rot = [f"{name} ({wie})" for name, (wie, _) in tests.items() if wie != "passed"]
    aus = [f"**{len(tests)} Tests, {len(rot)} nicht grün**" + (": " + ", ".join(rot) if rot else ""), ""]
    if ergebnisse:
        aus += ["Gerät: " + ergebnisse[0][0], "", "| Lage | gezählt | Finger, wie iOS sie meldete | was die Fläche daraus machte | hält noch |", "|---|---|---|---|---|"]
        aus += ["| " + " | ".join(teil or "–" for teil in (e[1:] + [""] * 5)[:5]) + " |" for e in ergebnisse]
    if werkzeug:
        aus += ["", "Werkzeug:", ""] + ["- " + w for w in dict.fromkeys(werkzeug)]
    return aus


def probe():
    aus = tabelle(["x Test Case '-[A.B test10Ruhig]' passed (3.2 seconds).", "Test Case '-[A.B test11]' failed (1.0 seconds).",
                   "FP-ERGEBNIS|iOS 27.2, 393 x 852|ruhig/streng|Fläche A 1|Fläche A los 1.60 s|zählt: losgelassen|", "FP-WERKZEUG Es gilt: ein Auftrag", "FP-WERKZEUG Es gilt: ein Auftrag"])
    assert aus[0] == "**2 Tests, 1 nicht grün**: test11 (failed)", aus[0]
    assert "| ruhig/streng | Fläche A 1 | Fläche A los 1.60 s | zählt: losgelassen | – |" in aus and aus.count("- Es gilt: ein Auftrag") == 1
    print("Tabelle stimmt")


if __name__ == "__main__":
    if "--probe" in sys.argv:
        probe()
    else:
        with open(sys.argv[1], encoding="utf-8", errors="replace") as protokoll:
            print("\n".join(tabelle(protokoll)))
