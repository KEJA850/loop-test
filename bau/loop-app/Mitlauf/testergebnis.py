"""T7 und T9: Vergleicht den Testbericht mit der Liste erwarteter Fehlschläge. Aufruf: testergebnis.py <Fassung> <junit.xml>
Mitlauf/erwartet-<Fassung>.txt, eine Zeile je Eintrag:   rot Klasse/testName  Grund      oder      muss Klasse 5   (so viele Fälle müssen gelaufen sein)
Rot, wenn etwas anderes scheitert, wenn ein erwarteter Fehlschlag grün ist oder wenn eine Pflichtklasse fehlt. Bei original wird nur gezählt."""
import sys, xml.etree.ElementTree as ET
from pathlib import Path
fassung, bericht = sys.argv[1], Path(sys.argv[2]); weg = []
if not bericht.exists(): raise SystemExit("::error::Kein Testbericht, vermutlich ließ sich etwas nicht übersetzen")
faelle = {f"{c.get('classname', '').split('.')[-1]}/{c.get('name').removesuffix('()')}": c.find("failure") is None and c.find("error") is None for c in ET.parse(bericht).iter("testcase")}
if not faelle: weg.append("Der Testbericht ist leer")
rot = {n for n, ok in faelle.items() if not ok}; print(f"{len(faelle)} Tests, {len(rot)} rot"); [print("  rot:", n) for n in sorted(rot)]
if fassung != "original":
    liste = Path(__file__).with_name(f"erwartet-{'test' if fassung == 'pruef' else fassung}.txt")      # der Prüfbau hat dieselben Tests; erwartet = set()
    for z in liste.read_text(encoding="utf-8").splitlines():
        w = z.split()
        if not w or w[0].startswith("#"): continue
        if w[0] == "rot" and len(w) > 2: erwartet.add(w[1])
        elif w[0] == "muss" and len(w) == 3:
            n = sum(k.startswith(w[1] + "/") for k in faelle)
            if n != int(w[2]): weg.append(f"{w[1]}: {n} Fälle gelaufen, erwartet {w[2]}")
        else: weg.append(f"{liste.name}: unlesbar oder ohne Grund: {z}")
    weg += [f"scheitert, steht nicht auf der Liste: {n}" for n in sorted(rot - erwartet)] + [f"sollte scheitern, ist aber grün oder fehlt: {n}" for n in sorted(erwartet - rot)]
for w in weg: print(f"::error::{w}")
sys.exit(bool(weg))
