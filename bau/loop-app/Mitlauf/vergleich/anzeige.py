"""Prüfung 8, erster Teil (T6a, F23): Stehen in seite.css dieselben Farben wie in Mitlauf/Gemeinsam/Anzeige/Farben.swift?
Die Webansicht kann Swift nicht lesen, darum gibt es jede Farbe zweimal. Aufruf: anzeige.py <Ordner Mitlauf>

So muss Farben.swift aussehen, damit dieses Skript sie findet: je Muster eine Liste für hell und eine für dunkel (klar, klarDunkel, zitrone, …),
mit denselben Namen wie in seite.css, nur ohne die zwei Striche davor. Halb durchsichtige Farben (rgba) stehen nicht darin.
    static let klarDunkel: [String: UInt32] = ["grund": 0x0C1419, "band-text": 0x8FD3B6]"""
import re
import sys
from pathlib import Path


def farben_der_seite(css):
    css = re.sub(r"/\*[\s\S]*?\*/", "", css)
    tafeln = {}
    # Nur der Block des Musters selbst, nicht seine Ausnahmen für Blätter (.d-klar.dunkel .blatt)
    for muster, dunkel, block in re.findall(r"(?:^|[}\n])\s*\.d-(\w+)(\.dunkel)?\s*\{([^}]*)\}", css):
        name = muster + ("Dunkel" if dunkel else "")
        tafeln.setdefault(name, {}).update(einzelne(block))
    # „hoch“ und „tief“ sind in jedem Muster gleich
    for name, tafel in tafeln.items():
        auswahl = r"\.telefon\.dunkel" if name.endswith("Dunkel") else r"\.telefon"
        for block in re.findall(rf"(?:^|[}}\n])\s*{auswahl}\s*\{{([^}}]*)\}}", css):
            tafel.update({n: f for n, f in einzelne(block).items() if n in ("hoch", "tief")})
    return tafeln


def einzelne(block):
    return {name: int(wert, 16) for name, wert in re.findall(r"--([\w-]+)\s*:\s*#([0-9A-Fa-f]{6})\b", block)}


def farben_in_swift(text):
    text = re.sub(r"/\*[\s\S]*?\*/|//[^\n]*", "", text)
    tafeln = re.findall(r"\blet\s+(\w+)\s*:\s*\[String\s*:\s*UInt32\]\s*=\s*\[([^\]]*)\]", text)
    return {name: {n: int(w, 16) for n, w in re.findall(r'"([\w-]+)"\s*:\s*0x([0-9A-Fa-f]{6})\b', inhalt)} for name, inhalt in tafeln}


def unterschiede(seite, swift):
    weg = []
    if len(seite) < 2 or not all({"grund", "text", "hoch", "tief"} <= set(t) for t in seite.values()):
        weg.append(f"In seite.css sind die Farben der Muster nicht zu finden, gelesen: {', '.join(sorted(seite)) or 'nichts'}")
    for muster in sorted(set(seite) | set(swift)):
        a, b = seite.get(muster), swift.get(muster)
        if a is None or b is None:
            weg.append(f"Das Muster {muster} gibt es nur in {'Farben.swift' if a is None else 'seite.css'}")
            continue
        for name in sorted(set(a) | set(b)):
            if a.get(name) != b.get(name):
                als_text = [f"#{x[name]:06X}" if name in x else "fehlt" for x in (a, b)]
                weg.append(f"Farbe {name} in {muster}: seite.css {als_text[0]}, Farben.swift {als_text[1]}")
    return weg


def main():
    mitlauf = Path(sys.argv[1])
    css, swift = mitlauf / "bau/seite/seite.css", mitlauf / "Gemeinsam/Anzeige/Farben.swift"
    fehlt = [p.relative_to(mitlauf).as_posix() for p in (css, swift) if not p.is_file()]
    if fehlt:
        sys.exit(f"::error::Farben nicht verglichen, es fehlt Mitlauf/{', Mitlauf/'.join(fehlt)} (T18a, T24)")
    seite = farben_der_seite(css.read_text(encoding="utf-8"))
    weg = unterschiede(seite, farben_in_swift(swift.read_text(encoding="utf-8")))
    for w in weg:
        print(f"::error::{w}")
    if not weg:
        print(f"{sum(map(len, seite.values()))} Farben in {len(seite)} Mustern gleich")
    sys.exit(bool(weg))


if __name__ == "__main__":
    main()
