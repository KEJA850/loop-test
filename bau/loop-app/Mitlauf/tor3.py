"""Tor 3 (T6 und „Fertige App umgekehrt“ in Abschnitt 5): öffnet die fertige App-Datei vor dem Hochladen. Aufruf: tor3.py <Fassung> Loop.ipa"""
import hashlib, plistlib, re, sys, zipfile
from pathlib import Path
from fassungen import AUSWEIS
import seite_und_kern as sk
fassung, datei = sys.argv[1:3]; weg = []; test = fassung in ("test", "pruef")
if fassung not in AUSWEIS: raise SystemExit(f"::error::unbekannte Fassung: {fassung}")
soll = AUSWEIS[fassung]; z = zipfile.ZipFile(datei); namen = z.namelist()
app = {m[0] for n in namen if (m := re.match(r"Payload/[^/]+\.app/", n))}
if len(app) != 1 or min(app) + "Info.plist" not in namen: raise SystemExit("::error::Das ist keine App-Datei")
app = app.pop(); lies = lambda n: plistlib.loads(z.read(app + n))
def strings(n):                                                                  # .strings liegt in der App als Plist
    try: return plistlib.loads(z.read(n))
    except plistlib.InvalidFileException:
        roh = z.read(n); t = roh.decode("utf-16" if roh[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8"); return dict(re.findall(r'"?(\w+)"?\s*=\s*"((?:[^"\\]|\\.)*)";', t))
def pruefe(ok, text): ok or weg.append(text)

# Steckmodule und Erweiterungen
plugins = {m[1] for n in namen if (m := re.search(r"/Frameworks/([^/]*Plugin)\.framework/", n))}
if test: pruefe(plugins == {"G7SensorPlugin"}, f"Steckmodule {sorted(plugins)}, erlaubt ist genau G7SensorPlugin")
else:
    for m in ("G7SensorPlugin", "OmnipodKitPlugin"): pruefe(m in plugins, f"{m} fehlt in der App")
teile = {m[1] for n in namen if (m := re.match(re.escape(app) + r"(?:PlugIns|Extensions)/([^/]+)\.appex/", n))}
erlaubt = {"Loop Widget Extension"} | (set() if test else {"Loop Status Extension"})
pruefe(teile == erlaubt, f"Erweiterungen {sorted(teile)}, erwartet {sorted(erlaubt)}")
pruefe(not any(n.startswith(app + "Watch/") for n in namen), "Uhr-App steckt in der App")
# Ausweis: Kennung, Name in jeder Sprache, Adresse, Symbol
i = lies("Info.plist"); kennung = i["CFBundleIdentifier"]
pruefe(re.fullmatch(rf"com\.[A-Z0-9]+\.{soll['kennung']}\.Loop", kennung), f"Kennung {kennung} gehört nicht zu {fassung}")
adressen = [s for u in i.get("CFBundleURLTypes", []) for s in u.get("CFBundleURLSchemes", [])]
pruefe(adressen == [soll["adresse"]], f"Adresse {adressen}, erwartet {soll['adresse']}")
symbol = i.get("CFBundleIcons", {}).get("CFBundlePrimaryIcon", {}).get("CFBundleIconName"); pruefe(symbol == soll["symbol"], f"Symbol {symbol}, erwartet {soll['symbol']}")
widget = "PlugIns/Loop Widget Extension.appex/"
if test:
    for ort, plist in (("App", i), ("Widget", lies(widget + "Info.plist") if app + widget + "Info.plist" in namen else {})):
        for k in ("CFBundleDisplayName", "CFBundleName"): pruefe(plist.get(k) == "Loop Test", f"{ort}: {k} ist {plist.get(k)!r}")
    for n in namen:
        if not re.fullmatch(re.escape(app) + r"(PlugIns/[^/]+\.appex/)?[^/]+\.lproj/InfoPlist\.strings", n): continue
        s = strings(n); wo = n[len(app):]
        for k in ("CFBundleDisplayName", "CFBundleName"): pruefe(s.get(k, "Loop Test") == "Loop Test", f"{wo}: {k} ist {s.get(k)!r}")
        for k, v in s.items(): pruefe(not k.endswith("UsageDescription") or v.startswith("Loop Test "), f"{wo}: {k} ist nicht unser Text")
    for k, v in i.items(): pruefe(not k.endswith("UsageDescription") or v.startswith("Loop Test "), f"Info.plist: {k} ist nicht unser Text")
    pruefe("Dexcom G7" in i.get("NSBluetoothAlwaysUsageDescription", ""), "Der Text zu Bluetooth ist nicht unserer")
    pruefe("NSUserActivityTypes" not in i, "NSUserActivityTypes steht noch in Info.plist")
else:
    pruefe(i.get("CFBundleDisplayName") == "Loop", f"Name {i.get('CFBundleDisplayName')!r}, erwartet Loop")
    pruefe("EnableOverridePresetIntent" not in i.get("NSUserActivityTypes", []), "Siri kann noch eine Voreinstellung einschalten (F11)")
pruefe(i.get("UISupportedInterfaceOrientations") == ["UIInterfaceOrientationPortrait"], "Die App dreht sich noch")
# Marken im Programm: sie beweisen, welche Schalter beim Übersetzen wirklich galten
def programm(ordner, plist): n = app + ordner + plist.get("CFBundleExecutable", ""); return z.read(n) if n in namen else b""
prog = {"App": programm("", i), "Widget": programm(widget, lies(widget + "Info.plist")) if app + widget + "Info.plist" in namen else b""}
for ort, b in prog.items():
    pruefe(b, f"{ort}: Programm nicht gefunden")
    pruefe((b"MITLAUF_TESTFASSUNG_AKTIV" in b) == test, f"{ort}: MITLAUF_TESTFASSUNG_AKTIV " + ("fehlt" if test else "steckt darin"))
pruefe((b"MITLAUF_PRUEFBAU" in prog["App"]) == (fassung == "pruef"), "MITLAUF_PRUEFBAU " + ("fehlt" if fassung == "pruef" else "steckt in der App"))
pruefe((b"MITLAUF_AUTOMATIK_GESPERRT" in prog["App"]) == (fassung == "fertig"), "MITLAUF_AUTOMATIK_GESPERRT " + ("fehlt, die Automatik ist nicht gesperrt" if fassung == "fertig" else "steckt in der App"))
# Die Seite (T6). Bei test und pruef liegt sie ganz in der App, sobald es Mitlauf/Test/Webansicht.swift gibt (T5). In der fertigen App steckt nichts davon, denn darin steht „gibt kein Insulin ab“
mitlauf = Path(__file__).resolve().parent; pflicht = sk.seite_ist_pflicht(mitlauf); liste, maengel = sk.seitendateien(mitlauf)
if pflicht: weg += maengel
summe = lambda b: hashlib.sha256(b).hexdigest()
soll_seite = {n: summe((mitlauf / sk.APP / n).read_bytes()) for n in liste if (mitlauf / sk.APP / n).is_file()}
if test and pflicht:
    for n, s in soll_seite.items():
        if app + n not in namen: weg.append(f"Seite: {n} fehlt in der App")
        elif summe(z.read(app + n)) != s: weg.append(f"Seite: {n} in der App hat eine andere Prüfsumme als in bau/seite")
    stand = f"Seite: {len(soll_seite)} Dateien, Prüfsummen verglichen"
elif test: stand = "Fehlt noch: die Seite (kommt mit Mitlauf/Test/Webansicht.swift, T19). Hier ist sie nicht geprüft"
elif not soll_seite: stand = "Fehlt noch: die Seite. Ob etwas davon in der App steckt, ist nicht geprüft"
else:
    for n in namen:
        if n.split("/")[-1] in soll_seite: weg.append(f"Seite: {n[len(app):]} steckt in der fertigen App")
        elif summe(z.read(n)) in soll_seite.values(): weg.append(f"Seite: {n[len(app):]} ist eine Datei der Seite unter anderem Namen, sie steckt in der fertigen App")
    stand = f"Seite: nach {len(soll_seite)} Dateien gesucht, unter ihrem Namen und unter ihrer Prüfsumme"
print(stand)
for w in weg: print(f"::error::{w}")
if not weg: print(f"Tor 3: die App-Datei passt zu {fassung}")
sys.exit(bool(weg))
