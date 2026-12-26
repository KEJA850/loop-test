"""Prüft die Prüfung: Jede Sperre und jede Pflichtzeile im Code einzeln kaputt machen, Tor 1 muss jedes Mal rot werden.
Aufruf: dreizehn.py [Ordner ws], nach den Patches 01 bis 06. Ausgang 1 = ein Fall blieb grün.
Zählt alle, die im Code stehen (SPERRE-05, PFLICHT-04-1), kommt eine dazu, läuft sie von selbst mit. Jede Stelle hat ihre eigene Nummer.
Die Dateien sind danach wie vorher."""
import re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from wortgleich import abweichungen, eine_datei
from sperren_pruefen import fehler
ws = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
def tor(p): return bool(fehler(ws, zaehlen=False))
def gleich(p): return bool(eine_datei(ws / "Loop", p.relative_to(ws / "Loop").as_posix()))   # nur die Datei, die gerade kaputt ist, sonst dauert es Minuten

def ab(text): print(f"::error::{text}"); sys.exit(1)
wo = {}
for p in (ws / "Loop").rglob("*.swift"):
    for x in p.read_text(encoding="utf-8").split("\n"):
        if not re.search(r"(SPERRE|PFLICHT)-\d", x): continue
        m = re.fullmatch(r"\s*#if .*// (SPERRE-\d\d|PFLICHT-\d\d-\d+)\s*", x)
        if not m: ab(f"Kennung steht nicht am Ende einer Kopfzeile: {x.strip()}")
        if m[1] in wo: ab(f"{m[1]} steht zweimal im Code, jede Stelle braucht ihre eigene Nummer")
        wo[m[1]] = p
erg, gruen = {}, []
def fall(art, nr, p, zeilen, pruefe):
    p.write_bytes("\n".join(zeilen).encode("utf-8")); rot = pruefe(p)
    erg.setdefault(art, [0, 0]); erg[art][0] += rot; erg[art][1] += 1
    if not rot: gruen.append(f"{nr} {art}")

vorher = bool(fehler(ws) or abweichungen(ws))
for nr, p in sorted(wo.items()):
    roh = p.read_bytes(); z = roh.decode("utf-8").split("\n"); i = next(k for k, x in enumerate(z) if x.rstrip().endswith("// " + nr))
    tiefe, sonst, j = 0, None, i + 1                             # j = zugehöriges #endif, sonst = #else
    while tiefe or not z[j].strip().startswith("#endif"):
        s = z[j].strip()
        if s.startswith("#if"): tiefe += 1
        elif s.startswith("#endif"): tiefe -= 1
        elif s == "#else" and not tiefe: sonst = j
        j += 1
    test = sonst or j; kopf = z[i].replace("#if !", "#if ") if "#if !" in z[i] else z[i].replace("#if ", "#if !")
    original = (i + 1, j) if "#if !" in z[i] else (sonst + 1, j) if sonst else None
    try:
        fall("weg", nr, p, z[:i] + z[i + 1:], tor)
        fall("umgedreht", nr, p, z[:i] + [kopf] + z[i + 1:], tor)
        fall("auskommentiert", nr, p, z[:i + 1] + ["// " + x for x in z[i + 1:test]] + z[test:], tor)
        fall("in /* */", nr, p, z[:i + 1] + ["/*"] + z[i + 1:test] + ["*/"] + z[test:], tor)
        fall("nur als Kommentar dahinter", nr, p, z[:i + 1] + ["let x = 0 // " + x.strip() for x in z[i + 1:test]] + z[test:], tor)
        if "#if !" not in z[i]: fall("wirkt auch ohne Schalter", nr, p, z[:i] + z[i + 1:test] + z[j + 1:], gleich)
        if original: k = next(k for k in range(*original) if z[k].strip()); fall("Original beschädigt", nr, p, z[:k] + z[k + 1:], gleich)
    finally: p.write_bytes(roh)
print("unverändert:", "rot" if vorher else "grün"); print(len(wo), "Sperren und Pflichtzeilen, rot bei:", ", ".join(f"{a} {r} von {n}" for a, (r, n) in erg.items()))
for g in gruen: print("::error::bleibt grün:", g)
sys.exit(bool(vorher or gruen or not wo))
