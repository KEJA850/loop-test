"""Legt unseren Ordner (bau/loop-app) über Loops Original. Aufruf im Original: python3 <unser Ordner>/Mitlauf/darueberlegen.py
Vorher sieht es nach, ob es wirklich genau dieses Original ist, ohne eine Änderung, mit allen Unterprojekten. Danach, ob nur das anders ist, was anders sein darf.
Unsere Dateien liegen in Mitlauf/ und patches/. Von Loops eigenen Dateien überschreiben sie nur die aus DARF_UEBERSCHREIBEN, die Unterprojekte ändern erst die Patches (schritt_neu.sh).
Zum Schluss nennt es die Prüfsumme unseres Ordners. Im öffentlichen und im privaten Projekt muss es dieselbe sein (T0)."""
import hashlib
import shutil
import subprocess
import sys
from pathlib import Path

LOOPS_STAND = "c35bca46311e1a1f5b587168b0524614a970404a"      # LoopWorkspace 3.14.15. Steht auch in den drei Abläufen
DARF_UEBERSCHREIBEN = {"LoopConfigOverride.xcconfig"}
DARF_DAZU = {".gitattributes", "LoopWorkspace.xcworkspace/xcshareddata/xcschemes/LoopTest.xcscheme"}
ORDNER_DAZU = ("Mitlauf/", "patches/", "OverrideAssetsLoop.xcassets/AppIconTest.appiconset/")
UNSER_PROJEKT = "eigen/"      # dorthin holt der Ablauf unser Projekt, es liegt nur zum Kopieren da


def git(*a):
    r = subprocess.run(["git", "-c", "core.quotepath=false", *a], capture_output=True)
    if r.returncode:
        raise SystemExit(f"::error::git {' '.join(a[:3])}: {r.stderr.decode('utf-8', 'replace').strip()[-300:]}")
    return r.stdout.decode("utf-8", "replace")


def unsere_dateien(ordner):
    return sorted(p.relative_to(ordner).as_posix() for p in ordner.rglob("*") if p.is_file() and "__pycache__" not in p.parts)


def pruefsumme(ordner):
    """Über Namen und Inhalt aller Dateien. Zeilenenden zählen nicht, Windows und Linux sollen dasselbe sagen."""
    h = hashlib.sha256()
    for d in unsere_dateien(ordner):
        inhalt = hashlib.sha256((ordner / d).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
        h.update(f"{inhalt}  {d}\n".encode("utf-8"))
    return h.hexdigest()[:16]


def geaendert():
    """Was im Hauptordner anders ist als im Original: Pfad -> M, A, D oder ??"""
    zeilen = [z for z in git("status", "--porcelain", "-z", "--untracked-files=all", "--no-renames").split("\0") if z]
    return {z[3:]: z[:2].strip() for z in zeilen if not z[3:].startswith(UNSER_PROJEKT)}


def original_pruefen(loops_stand=LOOPS_STAND):
    stand = git("rev-parse", "HEAD").strip()
    if stand != loops_stand:
        return [f"Das ist nicht Loops Original vom Stand {loops_stand[:7]}, sondern {stand[:7]}"]
    module = [z for z in git("submodule", "status", "--recursive").splitlines() if z]
    weg = [f"Unterprojekt fehlt oder steht auf einem anderen Stand: {z.split()[1]}" for z in module if z[0] != " "]
    if not module:
        weg.append("Loops Unterprojekte fehlen, beim Holen gehört submodules: recursive dazu")
    return weg + [f"Im Original ist schon etwas anders: {p}" for p in geaendert()]


def ordner_pruefen(dateien):
    loops = {z.split("\t", 1)[1]: z.split()[0] for z in git("ls-files", "-s", "-z").split("\0") if z}
    module = tuple(p + "/" for p, art in loops.items() if art == "160000")
    weg = []
    for d in dateien:
        if d.startswith(module):
            weg.append(f"{d} läge in einem Unterprojekt von Loop. Was Loop ändert, gehört in einen Patch")
        elif d in loops and d not in DARF_UEBERSCHREIBEN:
            weg.append(f"{d} würde eine Datei von Loop überschreiben, das ist nicht vorgesehen")
        elif d not in loops and d not in DARF_DAZU and not d.startswith(ORDNER_DAZU):
            weg.append(f"{d} hat hier nichts verloren. Unsere Dateien liegen in Mitlauf/ und patches/")
    return weg


def main(loops_stand=LOOPS_STAND):
    ordner = Path(__file__).resolve().parent.parent
    ws = Path.cwd().resolve()
    if ordner == ws:
        sys.exit("::error::Das ist schon der Arbeitsordner. Gestartet wird im Original die Datei aus unserem Ordner")
    dateien = unsere_dateien(ordner)
    weg = original_pruefen(loops_stand) or ordner_pruefen(dateien)
    if not weg:
        for d in dateien:
            (ws / d).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ordner / d, ws / d)
        weg += [f"Danach ist etwas anders, das nicht von uns kommt: {p}" for p in geaendert() if p not in dateien]
        weg += [f"Danach fehlt etwas oder ist anders: {d}" for d in dateien if (ws / d).read_bytes() != (ordner / d).read_bytes()]
    for w in weg[:30]:
        print(f"::error::{w}")
    if weg:
        sys.exit(1)
    ueber = [d for d in dateien if d in DARF_UEBERSCHREIBEN]
    print(f"Loops Original {loops_stand[:7]} ist unverändert. {len(dateien)} Dateien von uns liegen darüber, ersetzt sind nur: {', '.join(ueber) or 'keine'}")
    print(f"Prüfsumme unseres Ordners: {pruefsumme(ordner)}")


if __name__ == "__main__":
    main()
