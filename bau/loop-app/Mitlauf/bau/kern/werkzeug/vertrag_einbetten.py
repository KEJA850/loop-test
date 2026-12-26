"""Schreibt bau/beispiele/bruecke.schema.json wörtlich in den Kern: Sources/Kern/Vertrag/Vertragstext.swift.

Aufruf:  python -B werkzeug/vertrag_einbetten.py
Ohne den Stand, denn den prüft der Kern nicht, den schreibt er. Die Tests prüfen ihn gegen die Datei selbst.
Ein Test im Kern (VertragTests) wird rot, sobald Datei und Swift nicht mehr dasselbe sagen.
"""
import json
import os

HIER = os.path.dirname(os.path.abspath(__file__))
KERN = os.path.dirname(HIER)
QUELLE = os.path.join(KERN, "..", "beispiele", "bruecke.schema.json")
ZIEL = os.path.join(KERN, "Sources", "Kern", "Vertrag", "Vertragstext.swift")
OHNE = ("stand",)


def ohne_beschreibung(x):
    if isinstance(x, dict):
        return {k: ohne_beschreibung(v) for k, v in x.items() if k != "description" or not isinstance(v, str)}
    return [ohne_beschreibung(v) for v in x] if isinstance(x, list) else x


schema = json.load(open(QUELLE, encoding="utf-8"))
zeilen = []
for name in sorted(schema["$defs"]):
    if name.split(".")[0] in OHNE:
        continue
    zeilen.append("    " + json.dumps(name) + ":" + json.dumps(ohne_beschreibung(schema["$defs"][name]), ensure_ascii=False, separators=(",", ":")))
auftraege = json.dumps({k: v["bucht"] for k, v in schema["x-auftraege"].items()}, separators=(",", ":"))
text = '''/// NICHT VON HAND AENDERN. Erzeugt von `werkzeug/vertrag_einbetten.py` aus `bau/beispiele/bruecke.schema.json`.
///
/// Der Vertrag steht hier woertlich, damit es ihn nur einmal gibt. `Regel` liest ihn.
enum Vertragstext {
    /// Welche Auftraege es gibt, und ob sie buchen.
    static let auftraege = #"""
    ''' + auftraege + '''
    """#

    static let regeln = #"""
    {
''' + ",\n".join(zeilen) + '''
    }
    """#
}
'''
open(ZIEL, "w", encoding="utf-8", newline="\n").write(text)
print(len(text), "Zeichen,", len(zeilen), "Regeln")
