"""T5: trägt Mitlauf/ in Loops Projekt ein, dazu die Dateien der Seite und den Kern, und ändert alles, was iOS über die App sagt. Aufruf in ws: projekt_vorbereiten.py <Fassung>
Läuft nach Tor 1 und vor Tor 2, auf dem Mac und in der Vorprüfung an einer Kopie. Danach prüft es sich selbst (T6a, Prüfung 5)."""
import json, plistlib, re, sys
from pathlib import Path
from fassungen import SCHALTER
from pbxproj import Projekt
import seite_und_kern as sk
fassung = sys.argv[1]; ws = Path(sys.argv[2] if len(sys.argv) > 2 else "."); loop = ws / "Loop"; test = fassung in ("test", "pruef")
if fassung not in SCHALTER: raise SystemExit(f"::error::unbekannte Fassung {fassung}, in diesem Stand gibt es {', '.join(SCHALTER)}")
WIDGET = "Loop Widget Extension"
# Ziel -> Ordner oder einzelne Dateien in Mitlauf/. Wache und Testsätze braucht auch das Widget, und alles in Gemeinsam/Anzeige: was App und Live-Anzeige gleich zeigen (T18a, T24).
# Diesen Ordner gibt es erst mit der ersten Datei darin.
ANZEIGE = ["Gemeinsam/Anzeige"] if (ws / "Mitlauf/Gemeinsam/Anzeige").is_dir() else []
HINEIN = {"Loop": ["Gemeinsam", "Test" if test else "Fertig"], WIDGET: ["Widget", "Gemeinsam/Wache.swift", *ANZEIGE] + (["Test/TestTexte.swift"] if test else []), "LoopTests": ["Tests/Test" if test else "Tests/Fertig"]}
RAUS = ["WatchApp", "Loop Intent Extension"] + (["Loop Status Extension"] if test else [])

p = Projekt(loop / "Loop.xcodeproj/project.pbxproj"); o = p.o
if any(v.get("name") == "Mitlauf" for v in o.values()): raise SystemExit("::error::Das Projekt ist schon vorbereitet, zuerst auf den Anfang zurück")
verweise, soll = {}, {}
for ziel, orte in HINEIN.items():
    dateien = []
    for w in orte:                                              # jeder Ordner einzeln: Fehlt nur „Fertig“, stünde sonst immer noch die Wache da
        da = [ws / "Mitlauf" / w] if w.endswith(".swift") else sorted((ws / "Mitlauf" / w).rglob("*.swift"))
        if not da: raise SystemExit(f"::error::Für {ziel} liegt nichts in Mitlauf/{w}")
        dateien += da
    phase = p.phasen(ziel, "PBXSourcesBuildPhase")[0][1]; soll[ziel] = [d.name for d in dateien]
    for d in dateien:
        if not d.exists(): raise SystemExit(f"::error::{d} fehlt")
        pfad = "../" + d.relative_to(ws).as_posix()
        if pfad not in verweise: verweise[pfad] = p.neu("PBXFileReference", lastKnownFileType="sourcecode.swift", name=d.name, path=pfad, sourceTree="SOURCE_ROOT")
        # dieselbe Datei in zwei Zielen braucht zwei Einträge, das Ziel gehört darum in die Kennung
        k = p.neu("PBXBuildFile", fileRef=verweise[pfad], ziel=ziel); del o[k]["ziel"]; phase["files"].append(k)
# Seite und Kern (T5). Die Seite nur bei test und pruef und erst ab Test/Webansicht.swift, der Kern erst, wenn eine Datei in Mitlauf/Test ihn einbindet.
# Grundlage ist der Teil des Pakets für beide Apps. Sie kommt in alle vier Fassungen, sobald Package.swift sie nennt.
MITLAUF = ws / "Mitlauf"; pflicht = sk.seite_ist_pflicht(MITLAUF); seite, spaeter, fehlt = [], [], []
if test and pflicht: seite, fehlt = sk.seitendateien(MITLAUF)
elif test: spaeter.append("die Seite (kommt mit Mitlauf/Test/Webansicht.swift, T19)")
produkte, ziele = sk.paket(MITLAUF); module = []
if any("Kern" in sk.eingebundene(d) for d in (MITLAUF / "Test").rglob("*.swift")):
    if test: module.append("Kern")
elif test: spaeter.append("der Kern (kommt, sobald eine Datei in Mitlauf/Test „import Kern“ enthält)")
if "Grundlage" in produkte | ziele: module.append("Grundlage")
else: spaeter.append("Grundlage (steht noch nicht in Mitlauf/bau/kern/Package.swift)")
fehlt += [f"{m} lässt sich nicht einbinden: In Mitlauf/bau/kern/Package.swift gibt es kein Produkt mit diesem Namen" for m in module if m not in produkte]
if fehlt: raise SystemExit("\n".join(f"::error::{f}" for f in fehlt))
ARTEN = {".html": "text.html", ".css": "text.css", ".js": "sourcecode.javascript"}
beilagen = p.phasen("Loop", "PBXResourcesBuildPhase")[0][1]
for n in seite:
    pfad = f"../Mitlauf/{sk.APP}/{n}"; verweise[pfad] = p.neu("PBXFileReference", lastKnownFileType=ARTEN.get(Path(n).suffix, "file"), name=Path(n).name, path=pfad, sourceTree="SOURCE_ROOT")
    beilagen["files"].append(p.neu("PBXBuildFile", fileRef=verweise[pfad]))
if module:
    o[p.d["rootObject"]].setdefault("packageReferences", []).append(p.neu("XCLocalSwiftPackageReference", relativePath=f"../Mitlauf/{sk.KERNPAKET}"))
    for m in module:
        k = p.neu("XCSwiftPackageProductDependency", productName=m); p.ziel("Loop")[1].setdefault("packageProductDependencies", []).append(k)
        p.phasen("Loop", "PBXFrameworksBuildPhase")[0][1]["files"].append(p.neu("PBXBuildFile", productRef=k))
gruppe = p.neu("PBXGroup", children=list(verweise.values()), name="Mitlauf", sourceTree="<group>"); o[o[p.d["rootObject"]]["mainGroup"]]["children"].append(gruppe)
# Uhr, Siri und im Test Status: aus dem Einbau UND aus den Abhängigkeiten, sonst baut Xcode sie weiter mit
schluessel, ziel = p.ziel("Loop")
for _, ph in p.phasen("Loop", "PBXCopyFilesBuildPhase"): ph["files"] = [f for f in ph["files"] if p.dateiname(f).rsplit(".", 1)[0] not in RAUS]
ziel["dependencies"] = [d for d in ziel["dependencies"] if o[o[d]["target"]]["name"] not in RAUS]
# Dem Widget fehlt im Simulator-Test (Debug) sonst der Schalter
p.einstellungen(p.ziel(WIDGET)[1]["buildConfigurationList"], "Debug")["buildSettings"]["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "$(inherited) DEBUG"
p.sichern()

BLAU = "Loop Test liest damit nur die Zuckerwerte deines Dexcom G7. Mit deiner Pumpe verbindet sich die App nicht."
NIE = "Loop Test braucht das nicht. Tippe auf ‚Nicht erlauben‘."
FRAGEN = {"NSBluetoothAlwaysUsageDescription": BLAU, "NSBluetoothPeripheralUsageDescription": BLAU, **{k: NIE for k in ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription", "NSSiriUsageDescription", "NSCameraUsageDescription", "NSFaceIDUsageDescription", "NFCReaderUsageDescription")}}
info = loop / "Loop/Info.plist"; i = plistlib.loads(info.read_bytes())
i["UISupportedInterfaceOrientations"] = ["UIInterfaceOrientationPortrait"]
if test:
    i.update(FRAGEN); i["CFBundleName"] = "Loop Test"; del i["NSUserActivityTypes"]
    for f, wort in ((loop / "Loop/InfoPlist.xcstrings", FRAGEN), (loop / f"{WIDGET}/Bootstrap/InfoPlist.xcstrings", {})):
        d = json.loads(f.read_text(encoding="utf-8")); s = d["strings"]
        for k in ("CFBundleDisplayName", "CFBundleName"): del s[k]
        for k, text in wort.items():
            for l in s[k]["localizations"].values(): l["stringUnit"]["value"] = text
        f.write_text(json.dumps(d, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")
    w = loop / f"{WIDGET}/Bootstrap/Info.plist"; j = plistlib.loads(w.read_bytes()); j["CFBundleDisplayName"] = j["CFBundleName"] = "Loop Test"; w.write_bytes(plistlib.dumps(j, sort_keys=False))
    a = loop / "Common/Base.lproj/Intents.intentdefinition"; k = plistlib.loads(a.read_bytes())
    for x in k["INIntents"]: x["INIntentConfigurable"] = False
    a.write_bytes(plistlib.dumps(k, sort_keys=False))
else: i["NSUserActivityTypes"].remove("EnableOverridePresetIntent")
info.write_bytes(plistlib.dumps(i, sort_keys=False))

# Nachzählen an der geschriebenen Datei (T6a, Prüfung 5)
q = Projekt(p.pfad); weg = []
for z, namen in soll.items():
    hat = q.quellen(z); weg += [f"{n} steht {hat.count(n)}-mal im Ziel {z}" for n in namen if hat.count(n) != 1]
    fremd = "Test" if not test else "Fertig"
    weg += [f"{d.name} aus Mitlauf/{fremd} steckt im Ziel {z}" for d in (ws / "Mitlauf" / fremd).rglob("*.swift") if d.name in hat]
rest = {"LoopCore", "LoopUI", WIDGET} | (set() if test else {"Loop Status Extension"})
if set(q.haengt_an("Loop")) != rest: weg.append(f"Loop hängt an {q.haengt_an('Loop')}, erwartet {sorted(rest)}")
weg += [f"{n} wird noch eingebaut" for n in q.eingebaut("Loop") if n.rsplit(".", 1)[0] in RAUS]
# Seite und Kern: gezählt wird in der geschriebenen Datei, in jedem Ziel und jeder Phase. Was verlangt ist, steht hier noch einmal für sich
soll_seite = sk.seitendateien(MITLAUF)[0] if test and sk.seite_ist_pflicht(MITLAUF) else []
soll_module = {"Grundlage"} & (produkte | ziele) | ({"Kern"} if test and any("Kern" in sk.eingebundene(d) for d in (MITLAUF / "Test").rglob("*.swift")) else set())
hat_seite = [(z["name"], q.pfad_von(f)) for z in q.o.values() if z["isa"] == "PBXNativeTarget" for ph in z["buildPhases"] for f in q.o[ph].get("files", []) if "Mitlauf/bau/seite/" in q.pfad_von(f) or q.pfad_von(f).split("/")[-1] == sk.NUR_PC]
in_loop = [pfad.split(f"{sk.APP}/")[-1] for z, pfad in hat_seite if z == "Loop"]
weg += [f"{n} aus der Seite steht {in_loop.count(n)}-mal im Ziel Loop" for n in soll_seite if in_loop.count(n) != 1]
weg += [f"{n} aus bau/seite steckt im Ziel Loop, gehört bei {fassung} aber nicht hinein" for n in sorted(set(in_loop) - set(soll_seite))]
weg += [f"{pfad.split('/')[-1]} aus der Seite steckt im Ziel {z}, sie gehört nur nach Loop" for z, pfad in hat_seite if z != "Loop"]
for n in ("Kern", "Grundlage"):
    if q.produkte("Loop").count(n) != (n in soll_module): weg.append(f"{n} ist {q.produkte('Loop').count(n)}-mal in Loop eingebunden, verlangt {int(n in soll_module)}-mal (Fassung {fassung})")
for z, orte in HINEIN.items():
    for d in sorted({d for w in orte for d in ([MITLAUF / w] if w.endswith(".swift") else (MITLAUF / w).rglob("*.swift"))}):
        for m in sorted((sk.eingebundene(d) & {"Kern", "Grundlage"}) - (set() if z == WIDGET else soll_module)): weg.append(f"{d.relative_to(MITLAUF).as_posix()} braucht {m}, das Ziel {z} bekommt es bei {fassung} aber nicht")
# Braucht die Live-Anzeige etwas aus Gemeinsam, das nicht in ihr Ziel kommt? Sonst merkt es erst der Mac.
def ohne(d, texte=True):
    """ohne Kommentare. In Texten bleibt nur, was in \\( … ) steht, denn das ist Code. texte=False: Texte ganz weg, damit eine Klammer darin nicht mitzählt."""
    def ersatz(m): return '""' if m[0][0] == '"' and (not texte or "\\(" not in m[0]) else m[0][m[0].index("\\(") + 1:-1] if m[0][0] == '"' else "\n" * m[0].count("\n")
    return re.sub(r'"""[\s\S]*?"""|"(?:[^"\\\n]|\\.)*"|/\*[\s\S]*?\*/|//[^\n]*', ersatz, d.read_text(encoding="utf-8"))
def namen(d):
    """Was eine Datei auf oberster Ebene anlegt, und was in ihren Erweiterungen steht (zum Beispiel Farben als Color.zielband). Was private ist, sieht das Widget ohnehin nicht."""
    frei, innen, tiefe, erweitert, privat = [], [], 0, False, False
    for z in ohne(d, False).split("\n"):
        for m in re.finditer(r"[{};]|\b(?:file)?private\b(?!\()|\bextension\b|\b(?:enum|struct|class|actor|protocol|typealias|func|let|var)\s+(?!func\b|let\b|var\b)(\w+)", z):
            if m[0] in "{};": tiefe += {"{": 1, "}": -1, ";": 0}[m[0]]; privat = False; erweitert = erweitert and (tiefe > 0 or m[0] == "{")
            elif m[0].endswith("private"): privat = True
            elif m[0] == "extension": erweitert = tiefe == 0 and not privat
            elif privat: privat = False
            elif tiefe == 0: frei.append(m[1])
            elif tiefe == 1 and erweitert: innen.append((m[1], m[0][:3] in ("let", "var") and not re.match(r"\s*(?::[^={]*->|=\s*\{)", z[m.end():])))      # ein Wert mit Angabe wird mit Klammer aufgerufen wie eine Funktion
    return frei, innen
im_widget = "\n".join(ohne(d) for d in sorted((ws / "Mitlauf/Widget").rglob("*.swift")))
# Was das Widget selbst so nennt, zählt nicht: eigene Namen, Angaben einer Funktion, Namen am Anfang von { … in
angaben = re.findall(r"\b(?:func\s+\w+|init)\s*(?:<[^>]*>)?\(([^)]*)\)", im_widget) + re.findall(r"\{\s*\(?([\w, ]+?)\)?\s+in\b", im_widget)
selbst = set(re.findall(r"\b(?:enum|struct|class|actor|protocol|typealias|func|let|var)\s+(\w+)", im_widget)) | {n for a in angaben for n in re.findall(r"(\w+)\s*(?=:|,|$)", a)}
def benutzt(n, punkt, wert=False): return re.search(rf"\.{n}\b" + (r"(?!\s*\()" if wert else "") if punkt else rf"\b{n}\b" if n[0].isupper() else rf"(?<![.\w]){n}\b(?!:)", im_widget) and (punkt or n not in selbst)
for d in sorted((ws / "Mitlauf/Gemeinsam").rglob("*.swift")):
    if d.name in soll[WIDGET]: continue
    frei, innen = namen(d); treffer = [n for n in frei if benutzt(n, False)] + [n for n, wert in innen if benutzt(n, True, wert)]
    if treffer: weg.append(f"Das Widget benutzt {treffer[0]} aus Mitlauf/{d.relative_to(ws / 'Mitlauf').as_posix()}. Die Datei gehört nach Gemeinsam/Anzeige. Meint das Widget etwas Gleichnamiges von Apple, nenn es in der Datei anders")
for w in weg: print(f"::error::{w}")
if not weg: print(f"Projekt vorbereitet für {fassung}: {sum(map(len, soll.values()))} Einträge, ohne {', '.join(RAUS)}. Dazu {len(seite)} Dateien der Seite, eingebunden: {', '.join(module) or 'kein Paket'}")
for s in spaeter: print(f"Fehlt noch: {s}")
sys.exit(bool(weg))
