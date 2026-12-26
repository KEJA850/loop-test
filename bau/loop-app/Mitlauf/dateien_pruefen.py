"""T6a, Prüfung 6: jede übrige Datei nur öffnen, und die Schalter jeder Fassung gegen die Liste in fassungen.py halten. Aufruf in ws."""
import json, os, plistlib, re, shutil, subprocess, sys
import xml.dom.minidom
from pathlib import Path
import ablaeufe_pruefen
from fassungen import SCHALTER, AUSWEIS, NUR_TEST
ws = Path("."); weg = []; hinweise = []
def versuch(p, tun):
    try: tun(p)
    except Exception as e: weg.append(f"{p.as_posix()}: {type(e).__name__} {str(e).splitlines()[0][:150] if str(e) else ''}")
auf_github = "GITHUB_ACTIONS" in os.environ
# Der Ablauf holt Loops Original in den Arbeitsordner und unser Projekt nach eigen. Dort liegen die Abläufe, die GitHub wirklich startet. Loops eigene liegen im Arbeitsordner nur herum
# Im privaten Projekt liegen sie im Arbeitsordner selbst, zu erkennen an der Sperre in „4. Build Loop“
unsere = ws / "eigen/.github/workflows"; privat = ws / ".github/workflows/build_loop.yml"
if not unsere.is_dir() and privat.is_file() and ablaeufe_pruefen.NUR_PRIVAT["name"] in privat.read_text(encoding="utf-8"): unsere = privat.parent
ablaeufe = sorted(unsere.glob("*.yml"))
if not ablaeufe: (weg if auf_github else hinweise).append("Unsere Abläufe sind nicht geprüft, eigen/.github/workflows fehlt. Auf Kevins PC ist das richtig, dort prüft sie zusammenstellen.py")
try:
    import yaml
    for p in ablaeufe:
        versuch(p, lambda p: yaml.safe_load(p.read_text(encoding="utf-8"))["jobs"])
except ImportError: (weg if auf_github else hinweise).append("Abläufe nicht gelesen, Python fehlt das Paket yaml")
if ablaeufe: weg += ablaeufe_pruefen.maengel(unsere)[0]
r = subprocess.run([shutil.which("bash"), "-c", "ruby -c fastlane/Fastfile"], capture_output=True, text=True)
if r.returncode == 127: (weg if auf_github else hinweise).append("Fastfile nicht gelesen, Ruby fehlt")
elif r.returncode: weg.append(f"Fastfile: {r.stderr.strip()[:200]}")
for p in sorted((ws / "Mitlauf").glob("*.sh")):
    r = subprocess.run([shutil.which("bash"), "-n", p.as_posix()], capture_output=True, text=True); r.returncode and weg.append(f"{p.as_posix()}: {r.stderr.strip()[:200]}")
eigene = [ws / "Loop", ws / "Mitlauf", ws / "LoopOnboarding"]
for w in eigene:
    for p in sorted(w.rglob("*")):
        if p.suffix == ".plist" or p.name.endswith(".intentdefinition"): versuch(p, lambda p: plistlib.loads(p.read_bytes()))
        elif p.suffix == ".xcstrings": versuch(p, lambda p: json.loads(p.read_text(encoding="utf-8"))["strings"])
for p in sorted((ws / "LoopWorkspace.xcworkspace/xcshareddata/xcschemes").glob("*.xcscheme")): versuch(p, lambda p: xml.dom.minidom.parse(str(p)))
for f, soll in SCHALTER.items():
    p = ws / f"Mitlauf/Fassung-{f}.xcconfig"
    if not p.exists(): weg.append(f"{p.as_posix()} fehlt"); continue
    t = re.sub(r"//.*", "", p.read_text(encoding="utf-8")); e = dict(re.findall(r"^\s*(\w+)\s*=\s*(.*?)\s*$", t, re.M)); ist = set(e.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "").split()) - {"$(inherited)"}
    if ist != soll: weg.append(f"{p.name}: fehlt {' '.join(sorted(soll - ist)) or 'nichts'}, zu viel {' '.join(sorted(ist - soll)) or 'nichts'}")
    if t.count("SWIFT_ACTIVE_COMPILATION_CONDITIONS") != 1: weg.append(f"{p.name}: die Zeile mit den Schaltern steht nicht genau einmal da")
    k = AUSWEIS[f]; falsch = {n: e.get(n) for n, v in {"MAIN_APP_BUNDLE_IDENTIFIER": "com.${DEVELOPMENT_TEAM}.looptest", "MAIN_APP_DISPLAY_NAME": "Loop Test", "URL_SCHEME_NAME": "looptest", "APPICON_NAME": "AppIconTest"}.items() if e.get(n) != (v if k["kennung"] == "looptest" else None)}
    if falsch: weg.append(f"{p.name}: Kennung, Name, Adresse oder Symbol passt nicht: {falsch}")
if "#include" in re.sub(r"//.*", "", (ws / "LoopConfigOverride.xcconfig").read_text(encoding="utf-8")) and "--mit-fassung" not in sys.argv: weg.append("LoopConfigOverride.xcconfig enthält schon eine Fassung, sie gehört nicht ins Projekt (T2)")
# Bei fertig startet nur, was in erwartet-fertig.txt steht. Jede eigene Testklasse muss dort und in erwartet-fertig-automatik.txt stehen, auch ohne final, in einem Unterordner oder über eine Grundklasse,
# eine eigene (R19 der fertigen App: bau-7) oder eine von Loop wie LoopDataManagerTests (R20: bau-2)
def testklassen(ordner, bekannt):
    paare = [k for p in ordner.rglob("*.swift") for k in re.findall(r"^\s*(?:@\w+(?:\([^)]*\))?\s+)*(?:(?:final|public|open|internal)\s+)*class\s+(\w+)\s*:\s*(\w+)", p.read_text(encoding="utf-8", errors="replace"), re.M)]; klassen = set()
    while neu := {k for k, von in paare if von in bekannt or von in klassen} - klassen: klassen |= neu
    return klassen
if not NUR_TEST:
    klassen = testklassen(ws / "Mitlauf/Tests/Fertig", {"XCTestCase"} | testklassen(ws / "Loop/LoopTests", {"XCTestCase"}))
    def pflichtklassen(f): return {k: int(n) for k, n in re.findall(r"^muss (\w+) (\d+)\s*$", (ws / f"Mitlauf/erwartet-{f}.txt").read_text(encoding="utf-8"), re.M)}
    liste, automatik = pflichtklassen("fertig"), pflichtklassen("fertig-automatik")
    weg += [f"{k} liegt in Mitlauf/Tests/Fertig, fehlt aber in erwartet-fertig.txt und liefe nie" for k in sorted(klassen - set(liste))] + [f"{k} steht in erwartet-fertig.txt, die Klasse gibt es in Mitlauf/Tests/Fertig nicht" for k in sorted(set(liste) - klassen)]
    # Dieselbe Klasse steht auch in der Liste für fertig-automatik, mit der Zahl dort. 0 geht, aber nicht in beiden, sonst liefe sie nirgends (T7, R21 der fertigen App: bau-5)
    weg += [f"{k} liegt in Mitlauf/Tests/Fertig, fehlt aber in erwartet-fertig-automatik.txt. Läuft dort kein Fall, gehört eine 0 hin" for k in sorted(klassen - set(automatik))]
    def nur_grundklasse(k):
        """Eine eigene Klasse ohne eigenen Fall, von der eine andere erbt. Sie darf in beiden Listen mit 0 stehen"""
        for p in (ws / "Mitlauf/Tests/Fertig").rglob("*.swift"):
            t = re.sub(r'"(?:[^"\\\n]|\\.)*"|/\*[\s\S]*?\*/|//[^\n]*', "", p.read_text(encoding="utf-8", errors="replace")); m = re.search(rf"\bclass\s+{k}\b[^{{]*\{{", t)
            if not m: continue
            tiefe, i = 1, m.end()
            while tiefe and i < len(t): tiefe += {"{": 1, "}": -1}.get(t[i], 0); i += 1
            return not re.search(r"\bfunc\s+test", t[m.end():i]) and any(re.search(rf"\bclass\s+\w+\s*:\s*{k}\b", q.read_text(encoding="utf-8", errors="replace")) for q in (ws / "Mitlauf/Tests/Fertig").rglob("*.swift"))
        return False
    weg += [f"{k} steht in beiden Listen mit 0 Fällen und liefe nirgends" for k in sorted(klassen) if liste.get(k) == 0 == automatik.get(k) and not nur_grundklasse(k)]
    # In dieser Liste stehen auch Klassen von Loop. Jede muss es irgendwo geben, sonst merkt es erst der Mac
    alle_klassen = {k for p in ws.glob("*/**/*.swift") if "Mitlauf/bau/" not in p.as_posix() and "Test" in p.as_posix() for k in re.findall(r"\bclass\s+(\w+)", p.read_text(encoding="utf-8", errors="replace"))}
    weg += [f"{k} steht in erwartet-fertig-automatik.txt, die Klasse gibt es nirgends" for k in sorted(set(automatik) - alle_klassen)]
for h in hinweise: print(f"::warning::{h}")
for w in weg: print(f"::error::{w}")
if not weg: print("Prüfung 6: alle Dateien lassen sich öffnen, die Schalter stimmen")
sys.exit(bool(weg))
