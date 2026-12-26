"""Tor 1, zweiter Teil: Ohne unsere Schalter muss jede geänderte Loop-Datei Loops Original sein.
Aufruf: wortgleich.py [Ordner ws], nach den Patches 01 bis 06 und VOR 07-fertig. Ausgang 1 = Abweichung.
Verglichen wird mit dem festgelegten Stand des Untermoduls Loop (git show HEAD:Datei). Leerzeilen zählen nicht."""
import functools, re, subprocess, sys
from pathlib import Path

# Kopfzeile -> ist der Block ohne Schalter weg? Jede andere Schreibweise mit unseren Wörtern ist ein Fehler.
KOPF = {"#if TESTFASSUNG": True, "#if TESTFASSUNG || AUTOMATIK_GESPERRT": True, "#if !TESTFASSUNG": False}
WORTE = ("TESTFASSUNG", "AUTOMATIK_GESPERRT", "VOLLFASSUNG", "PRUEFBAU")

def git(ordner, *a):
    return subprocess.run(["git", "-C", str(ordner), *a], capture_output=True, check=True).stdout.decode("utf-8", "replace")

def fertig(text):
    """Was der Compiler sieht, wenn keiner unserer Schalter gesetzt ist. Loops eigene #if bleiben stehen."""
    aus, stapel = [], []                                        # Stapel: [unser Block?, Zweig aktiv?]
    for z in text.replace("\r\n", "\n").split("\n"):
        s = z.strip(); kopf = s.split("//")[0].strip()
        if s.startswith("#if"):
            # Nur 07 und 08 gelten auch bei fertig. Ohne Kennung abgeschrieben wäre ein Umweg für den Test dort aktiv (R19 der fertigen App: bau-1)
            if "AUTOMATIK_GESPERRT" in kopf and not re.search(r"// SPERRE-0[78]\s*$", s): raise ValueError(f"diese Kopfzeile dürfen nur SPERRE-07 und 08 haben: {s}")
            if kopf in KOPF: stapel.append([True, not KOPF[kopf]]); continue
            if any(w in s for w in WORTE): raise ValueError(f"unbekannte Kopfzeile: {s}")
            stapel.append([False, True])
        elif s.startswith("#elseif"):
            if stapel[-1][0] or any(w in s for w in WORTE): raise ValueError(f"#elseif ist bei unseren Schaltern nicht erlaubt: {s}")
        elif kopf == "#else" and stapel[-1][0]: stapel[-1][1] = not stapel[-1][1]; continue
        elif kopf == "#endif" and stapel.pop()[0]: continue
        if s and all(aktiv for _, aktiv in stapel): aus.append(z)
    return aus

def aufgeloest(text, gesetzt):
    """Was der Compiler sieht, wenn genau diese von unseren Schaltern gesetzt sind. Loops eigene #if bleiben mit beiden Zweigen stehen, die Zeilenzahl bleibt gleich.
    Für tor1.py und sperren_pruefen.py: Wer im ganzen Text zählt, übersieht einen Aufruf, der nur im falschen Zweig steht (R19 der fertigen App: bau-4)."""
    aus, stapel = [], []                                        # Stapel: [unser Block?, Zweig aktiv?]
    for z in text.replace("\r\n", "\n").split("\n"):
        kopf = z.split("//")[0].strip()
        if re.match(r"#if\b", kopf):
            worte = re.findall(r"\w+", kopf[3:]); unser = [w in WORTE for w in worte]
            if any(unser) and not all(unser): raise SystemExit(f"::error::unsere Schalter und Loops eigene stehen in einer Kopfzeile: {kopf}")
            stapel.append([all(unser), not all(unser) or eval(re.sub(r"\w+", lambda m: str(m[0] in gesetzt), kopf[3:]).replace("||", " or ").replace("&&", " and ").replace("!", " not ").strip())]); aus.append(""); continue
        if stapel and stapel[-1][0] and kopf.startswith("#elseif"): raise SystemExit(f"::error::#elseif ist bei unseren Schaltern nicht erlaubt: {kopf}")
        if stapel and stapel[-1][0] and kopf == "#else": stapel[-1][1] = not stapel[-1][1]; aus.append(""); continue
        if stapel and kopf == "#endif": stapel.pop(); aus.append(""); continue
        aus.append(z if all(a for _, a in stapel) else "")
    return "\n".join(aus)

@functools.lru_cache(None)
def original(loop, d): return fertig(git(loop, "show", f"HEAD:{d}"))
def eine_datei(loop, d):
    """Fehlertext oder nichts: Ist diese Loop-Datei ohne Schalter Loops Original?"""
    try: return None if fertig((loop / d).read_bytes().decode("utf-8", "replace")) == original(loop, d) else f"{d}: ohne Schalter nicht mehr Loops Original"
    except (OSError, ValueError) as e: return f"{d}: {e}"

def abweichungen(ws):
    ws = Path(ws); loop = ws / "Loop"; weg = []
    # Nur Unterprojekte melden: Eigene Dateien in ws dürfen geändert sein (Fassung aus T2, PC-Programm aus T6a).
    module = {z.split("\t", 1)[1] for z in git(ws, "ls-files", "-s", "-z").split("\0") if z.startswith("160000")}
    weg += [f"{d}: Patches dürfen nur Loop ändern" for d in git(ws, "diff", "--name-only", "-z").split("\0") if d in module and d != "Loop"]
    weg += [f"{d}: neue Datei, Eigenes gehört nach Mitlauf/" for d in git(loop, "ls-files", "--others", "--exclude-standard", "-z").split("\0") if d]
    dateien = [d for d in git(loop, "diff", "--name-only", "-z", "HEAD").split("\0") if d]
    if not dateien: weg.append("keine geänderte Datei gefunden, laufen die Patches vorher?")
    return weg + [f for d in dateien if (f := eine_datei(loop, d))]

if __name__ == "__main__":
    weg = abweichungen(sys.argv[1] if len(sys.argv) > 1 else ".")
    for w in weg: print(f"::error::{w}")
    if not weg: print("Wortgleich-Prüfung: ohne Schalter überall Loops Original")
    sys.exit(bool(weg))
