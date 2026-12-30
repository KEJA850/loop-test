"""Sucht ein iPhone für die Fingerprobe aus und legt es an. Gibt seine Kennung aus.

python3 geraet.py <neueste|aelteste> <klein|mittel|gross>
python3 geraet.py --probe   prüft nur die Auswahl, mit erfundenen Angaben, ohne Mac

Genommen wird, was der Mac hat. Hat eine Fassung kein passendes iPhone, kommt die nächste dran. Was da ist und warum etwas nicht passt,
steht auf der Fehlerausgabe.
"""
import json
import plistlib
import re
import subprocess
import sys
import tempfile
from pathlib import Path

AELTESTES_IOS = (17, 0)     # wie IPHONEOS_DEPLOYMENT_TARGET in projekt_machen.py
MITTE = 393
# Nur wenn nirgends ein Maß steht. Die App schreibt ihre wirkliche Größe selbst ins Protokoll.
NACH_NAMEN = {"klein": r"SE|mini", "mittel": r"iPhone \d+$", "gross": r"Pro Max|Plus"}


def lies(geraet, name):
    """Leer, wenn es die Datei nicht gibt oder darin Unsinn steht."""
    try:
        inhalt = plistlib.loads((Path(geraet["bundlePath"]) / "Contents/Resources" / name).read_bytes())
    except Exception:
        return {}
    return inhalt if isinstance(inhalt, dict) else {}


def groesse(geraet):
    """Breite und Höhe in Punkten, sonst leer. Bis Xcode 26 stehen sie in profile.plist, seit Xcode 27 nur noch in capabilities.plist."""
    profil, kann = lies(geraet, "profile.plist"), lies(geraet, "capabilities.plist").get("capabilities")
    kann = kann if isinstance(kann, dict) else {}
    masse = [[profil.get("mainScreen" + n) for n in ("Width", "Height", "Scale")]]
    masse += [[d.get(n) for n in ("width", "height", "scale")] for d in kann.get("displays") or [] if d.get("displayType") == "integrated"]
    masse += [[(kann.get("ScreenDimensionsCapability") or {}).get("main-screen-" + n) for n in ("width", "height", "scale")]]
    for breite, hoehe, mal in masse:
        if breite and hoehe and mal:
            return tuple(sorted((round(breite / mal), round(hoehe / mal))))
    return None


def nummer(text):
    return tuple(int(z) for z in re.findall(r"\d+", text))


def iphones(fassung):
    return [t for t in fassung.get("supportedDeviceTypes") or [] if re.match(r"iPhone (SE|\d+)", t["name"])]


def warum_nicht(f, xcode):
    """Leer, wenn die Fassung taugt."""
    if not f.get("isAvailable"):
        return "nicht verfügbar"
    if not re.search(r"SimRuntime\.iOS-\d+(-\d+)+$", f["identifier"]):
        return "gehört einem einzigen Gerät"
    if nummer(f["version"]) < AELTESTES_IOS:
        return "zu alt für die App"
    # Ein Xcode kann keine App auf ein iOS bringen, das eine Hauptnummer weiter ist
    return "zu neu für dieses Xcode" if nummer(f["version"])[0] > xcode[0] else ""


def waehle(fassungen, welche, wie, xcode, groesse=groesse):
    """Alle, die passen, das beste zuerst: (Breite, Höhe), Name, Kennung des Geräts, Kennung der Fassung."""
    fassungen = sorted((f for f in fassungen if not warum_nicht(f, xcode)), key=lambda f: nummer(f["version"]), reverse=welche == "neueste")
    schluessel = {"klein": lambda p: (p[0], p[1]["name"]), "gross": lambda p: ((-p[0][0], -p[0][1]), p[1]["name"]), "mittel": lambda p: (abs(p[0][0] - MITTE), [-z for z in nummer(p[1]["name"])[:1]], p[1]["name"])}[wie]
    aus = []
    for f in fassungen:
        mit = [(groesse(t), t) for t in iphones(f) if groesse(t)]
        aus += [(g, t["name"], t["identifier"], f["identifier"]) for g, t in sorted(mit, key=schluessel)]
    for f in fassungen:
        aus += [(None, t["name"], t["identifier"], f["identifier"]) for t in reversed(iphones(f)) if not groesse(t) and re.search(NACH_NAMEN[wie], t["name"])]
    return aus


def gruende(fassungen, xcode, groesse=groesse):
    """Je Fassung eine Zeile. Fehlt ein Maß, dazu, was in den Dateien des ersten solchen iPhones steht."""
    aus, ohne = [], None
    for f in fassungen:
        if "iOS" not in f["identifier"]:
            continue
        alle = iphones(f)
        mit = [t for t in alle if groesse(t)]
        ohne = ohne or next((t for t in alle if t not in mit), None)
        aus.append(f"{f['identifier'].split('.')[-1]} ({f['version']}): {len(f.get('supportedDeviceTypes') or [])} Geräte, {len(alle)} iPhones, {len(mit)} mit Maßen. {warum_nicht(f, xcode) or 'taugt'}")
    if ohne:
        aus.append(f"Ohne Maße, zum Beispiel {ohne['name']}: profile.plist nennt {sorted(lies(ohne, 'profile.plist')) or 'nichts'}, capabilities.plist {sorted(lies(ohne, 'capabilities.plist').get('capabilities') or {}) or 'nichts'}")
    return aus


def probe():
    masse = {"iPhone SE (3rd generation)": (375, 667), "iPhone 17": (402, 874), "iPhone 16": (393, 852), "iPhone 15": (393, 852), "iPhone 17 Pro Max": (440, 956), "iPhone 18 Pro Max": (440, 956), "iPhone 99": None}
    typen = [{"name": n, "identifier": "typ." + n} for n in [*masse, "iPhone Klapp", "iPad mini"]]
    def f(name, version, geht=True, typen=typen):
        return {"identifier": "com.apple.CoreSimulator.SimRuntime." + name, "version": version, "isAvailable": geht, "supportedDeviceTypes": typen}
    fassungen = [f("iOS-26-5", "26.5"), f("iOS-27-2", "27.2"), f("iOS-27-2-iPhone19-4", "27.3"), f("iOS-28-0", "28.0"), f("iOS-16-4", "16.4"), f("iOS-18-5", "18.5"), f("iOS-17-5", "17.5", geht=False), f("watchOS-27-0", "27.0")]
    def erstes(welche, wie, xcode=(27, 1), fassungen=fassungen, masse=lambda t: masse.get(t["name"])):
        g, name, _, fassung = waehle(fassungen, welche, wie, xcode, masse)[0]
        return g, name, fassung.split(".")[-1]
    assert erstes("neueste", "klein") == ((375, 667), "iPhone SE (3rd generation)", "iOS-27-2")
    assert erstes("neueste", "mittel") == ((393, 852), "iPhone 16", "iOS-27-2"), erstes("neueste", "mittel")
    assert erstes("aelteste", "gross") == ((440, 956), "iPhone 17 Pro Max", "iOS-18-5")
    assert erstes("neueste", "mittel", (18, 5))[2] == "iOS-18-5"
    assert waehle(fassungen, "neueste", "klein", (17, 0), lambda t: None) == []
    # Die neueste Fassung kennt kein iPhone: die nächste
    for leer in ([], None, [{"name": "iPhone Klapp", "identifier": "typ.k"}]):
        assert erstes("neueste", "klein", fassungen=[f("iOS-27-2", "27.2", typen=leer), f("iOS-27-0", "27.0")])[2] == "iOS-27-0"
    # Nirgends ein Maß, so war es im Lauf vom 30.12.2026: Dann entscheidet der Name, und es steht da, warum
    ohne = lambda t: None
    assert [erstes("neueste", wie, masse=ohne)[1:] for wie in ("klein", "mittel", "gross")] == [("iPhone SE (3rd generation)", "iOS-27-2"), ("iPhone 99", "iOS-27-2"), ("iPhone 18 Pro Max", "iOS-27-2")]
    zeilen = gruende(fassungen, (27, 1), ohne)
    assert "iOS-27-2 (27.2): 9 Geräte, 7 iPhones, 0 mit Maßen. taugt" in zeilen, zeilen
    assert any(z.startswith("iOS-28-0") and z.endswith("zu neu für dieses Xcode") for z in zeilen) and "Ohne Maße, zum Beispiel iPhone SE" in zeilen[-1] and not any("watchOS" in z for z in zeilen)
    # Die Dateien selbst, alt, neu und unbrauchbar
    integriert = {"displayType": "integrated", "width": 1206, "height": 2622, "scale": 3}
    for profil, kann, soll in [
        ({"mainScreenWidth": 1206, "mainScreenHeight": 2622, "mainScreenScale": 3.0}, None, (402, 874)),
        ({"modelIdentifier": "x"}, {"displays": [{"displayType": "tvOut", "width": 720, "height": 480, "scale": 1}, integriert]}, (402, 874)),
        ({}, {"ScreenDimensionsCapability": {"main-screen-width": 750, "main-screen-height": 1334, "main-screen-scale": 2}}, (375, 667)),
        ({"mainScreenWidth": 1206, "mainScreenHeight": 2622, "mainScreenScale": 0}, None, None), ({}, {"displays": None}, None), (None, None, None),
    ]:
        with tempfile.TemporaryDirectory() as ordner:
            dort = Path(ordner) / "Contents/Resources"
            dort.mkdir(parents=True)
            if profil is not None:
                (dort / "profile.plist").write_bytes(plistlib.dumps(profil))
            (dort / "capabilities.plist").write_bytes(b"Unsinn" if kann is None else plistlib.dumps({"capabilities": {k: v for k, v in kann.items() if v}}))
            assert groesse({"bundlePath": ordner}) == soll, (profil, kann)
    assert groesse({}) is None
    print("Auswahl stimmt")


def xcrun(*was):
    return subprocess.run(["xcrun", *was], check=True, capture_output=True, text=True).stdout


if __name__ == "__main__":
    if "--probe" in sys.argv:
        probe()
        sys.exit()
    fassungen, xcode = json.loads(xcrun("simctl", "list", "runtimes", "--json"))["runtimes"], nummer(xcrun("--sdk", "iphonesimulator", "--show-sdk-version"))
    print("\n".join(gruende(fassungen, xcode)), file=sys.stderr)
    for mass, name, typ, fassung in waehle(fassungen, sys.argv[1], sys.argv[2], xcode):
        try:
            kennung = xcrun("simctl", "create", "Fingerprobe", typ, fassung).strip()
        except subprocess.CalledProcessError as fehler:
            print(f"{name} lässt sich nicht anlegen: {fehler.stderr.strip()}", file=sys.stderr)
            continue
        print(f"Genommen: {name}, {'%d x %d' % mass if mass else 'Maße unbekannt'}, {fassung.split('.')[-1]}", file=sys.stderr)
        print(kennung)
        sys.exit()
    sys.exit("Kein iPhone lässt sich anlegen")
