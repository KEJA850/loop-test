"""Sagt, warum das Testprogramm abgestürzt ist. In test.log steht nur, dass es neu startete. Aufruf: abstuerze.py <Ordner mit .ips-Dateien> [Datei, in die alles kommt]
Prüft nichts und ist nie rot, es hilft nur beim Suchen. Gleiche Abstürze stehen einmal da, mit ihrer Anzahl."""
import json
import sys
from pathlib import Path


def stellen(ordner):
    """Je Absturzbericht von Loop die erste Stelle, die nicht zu Apple gehört, zum Beispiel AlertStoreTests.swift:781. Nicht zu erkennen heißt „unbekannt“."""
    aus = []
    for p in von_loop(Path(ordner)):
        try:
            d = json.loads(p.read_text(encoding="utf-8", errors="replace").partition("\n")[2])
            bilder = [b.get("name", "?") for b in d["usedImages"]]
            eigene = [f for f in d["threads"][d["faultingThread"]]["frames"] if bilder[f["imageIndex"]].startswith("Loop") and not f.get("sourceFile", "<").endswith("compiler-generated>") and "sourceFile" in f]
            aus.append(f"{eigene[0]['sourceFile'].split('/')[-1]}:{eigene[0].get('sourceLine', '?')}")
        except (ValueError, KeyError, IndexError, TypeError, AttributeError):
            aus.append("unbekannt")
    return aus


def von_loop(ordner):
    # Auf dem Rechner bei GitHub stürzt immer irgendein Dienst von Apple ab. Uns gehen nur Loop und das Testprogramm etwas an
    return [p for p in sorted(ordner.expanduser().glob("*.ips")) if p.name.startswith(("Loop", "xctest"))]


def grund(p):
    kopf, _, rest = p.read_text(encoding="utf-8", errors="replace").partition("\n")
    d = json.loads(rest)
    bilder = [b.get("name", "?") for b in d.get("usedImages", [])]
    aus = [f"{json.loads(kopf).get('app_name', '?')}: {d.get('exception', {}).get('type', '?')} {d.get('exception', {}).get('signal', '')}"]
    aus += [f"  {t.strip()[:400]}" for texte in d.get("asi", {}).values() for t in texte]
    aus += [f"  {t[:400]}" for t in d.get("termination", {}).get("reasons", [])]
    faden = d.get("threads", [])[d.get("faultingThread", 0)]
    for f in faden.get("frames", [])[:25]:
        bild = bilder[f["imageIndex"]] if f.get("imageIndex", -1) < len(bilder) else "?"
        ort = f" ({f['sourceFile']}:{f.get('sourceLine', '?')})" if "sourceFile" in f else ""
        aus.append(f"    {bild}: {f.get('symbol', '?')[:160]}{ort}")
    return "\n".join(aus)


def main():
    gruende = {}
    alle = sorted(Path(sys.argv[1]).glob("*.ips"))
    for p in von_loop(Path(sys.argv[1])):
        try:
            g = grund(p)
        except (ValueError, KeyError, IndexError, TypeError, AttributeError) as e:
            g = f"{p.name}: nicht lesbar, {type(e).__name__}"
        gruende.setdefault(g, []).append(p.name)
    text = "\n\n".join(f"{len(n)}-mal, zuerst {n[0]}\n{g}" for g, n in gruende.items()) or f"Kein Absturzbericht von Loop gefunden, {len(alle)} von anderen Programmen"
    print(text)
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text(text + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
