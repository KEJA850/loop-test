"""Steht jede nachgemachte Zeile (hinter ihr `// = <Datei>`) wirklich so in Loop? Aufruf: attrappen_pruefen.py <build-src>"""
import re, sys
from pathlib import Path
HIER, Q = Path(__file__).resolve().parent, Path(sys.argv[1])
def glatt(t): return re.sub(r"\b(public|open|final|private\(set\)|convenience|required) ", "", re.sub(r"\s+", " ", t)).replace("( ", "(").replace(" )", ")").strip()
text, schlecht, zahl = {}, [], 0
for p in sorted((HIER / "ersatz").rglob("*.swift")):
    for n, z in enumerate(p.read_text(encoding="utf-8").split("\n"), 1):
        m = re.match(r"\s*(.+?)\s*// = (\S+)$", z)
        if not m: continue
        zahl += 1
        if m[2] not in text: text[m[2]] = glatt((Q / m[2]).read_text(encoding="utf-8"))
        kopf = m[1]
        if "func forNewCarbEntry" in kopf: kopf = "class func forNewCarbEntry() -> NSUserActivity"
        kopf = re.sub(r"\s*\{(?! _ in \}\)).*$", "", kopf)          # nur die Deklaration, ohne unseren Rumpf
        if glatt(kopf) not in text[m[2]]: schlecht.append(f"{p.name}:{n}: steht so nicht in {m[2]}: {glatt(kopf)[:140]}")
for s in schlecht: print("::error::", s)
print(f"{zahl} nachgemachte Zeilen geprueft, {len(schlecht)} falsch")
sys.exit(bool(schlecht))
