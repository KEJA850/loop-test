"""Sucht das kleinste iPhone, das dieser Mac nachstellen kann, legt es an und gibt seine Kennung aus (Lauf D2).

Fertig angelegt sind dort nur neue iPhones (17e, 17, 18 Pro). Ein iPhone SE laesst sich anlegen, wenn die iOS-Fassung es noch kennt.
Kennt keine eines mit 375 Punkten, nimmt er das schmalste. Die Seite misst 375 und 320 Punkte dann trotzdem, nachgestellt
in derselben Schrift (App/Drehbuch.js).

python3 kleinstes_iphone.py --probe   prueft nur die Auswahl, mit erfundenen Angaben, ohne Mac
"""
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

AELTESTES_IOS = (17, 6)
# Falls die Angaben des Geraets nicht zu lesen sind
BEKANNT = {"iPhone SE (2nd generation)": (375, 667), "iPhone SE (3rd generation)": (375, 667), "iPhone 12 mini": (375, 812), "iPhone 13 mini": (375, 812)}
UNBEKANNT = (999, 999)


def groesse(geraet):
    """Breite und Hoehe in Punkten."""
    try:
        angaben = plistlib.loads((Path(geraet["bundlePath"]) / "Contents/Resources/profile.plist").read_bytes())
        mal = float(angaben["mainScreenScale"])
        return tuple(sorted((round(angaben["mainScreenWidth"] / mal), round(angaben["mainScreenHeight"] / mal))))
    except (KeyError, OSError, ValueError, ZeroDivisionError, plistlib.InvalidFileException):
        return BEKANNT.get(geraet["name"], UNBEKANNT)


def waehle(fassungen, groesse=groesse):
    """Alle, das kleinste zuerst. Bei gleicher Groesse das neueste iOS."""
    alle = []
    for f in fassungen:
        nummer = tuple(int(z) for z in re.findall(r"\d+", f.get("version", "")))
        # Manche Fassung gehoert einem einzigen Geraet (iOS-27-2-iPhone19-4, ein Klapphandy)
        if not f.get("isAvailable") or not re.search(r"SimRuntime\.iOS-\d+(-\d+)+$", f["identifier"]) or nummer < AELTESTES_IOS:
            continue
        for g in f.get("supportedDeviceTypes", []):
            if re.match(r"iPhone (SE|\d+)", g["name"]):
                alle.append((groesse(g), tuple(-z for z in nummer), g["name"], g["identifier"], f["identifier"]))
    return sorted(alle)


def probe():
    def g(name):
        return {"name": name, "identifier": "typ." + name}
    erfunden = [
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-0", "version": "27.0", "isAvailable": True, "supportedDeviceTypes": [g("iPhone 17"), g("iPhone SE (3rd generation)"), g("iPhone 13 mini"), g("iPad mini")]},
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-2", "version": "27.2", "isAvailable": True, "supportedDeviceTypes": [g("iPhone 17"), g("iPhone SE (3rd generation)")]},
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4", "version": "27.2", "isAvailable": True, "supportedDeviceTypes": [g("iPhone Duo"), g("iPhone SE (2nd generation)")]},
        {"identifier": "com.apple.CoreSimulator.SimRuntime.iOS-16-4", "version": "16.4", "isAvailable": True, "supportedDeviceTypes": [g("iPhone SE (2nd generation)")]},
        {"identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-27-0", "version": "27.0", "isAvailable": True, "supportedDeviceTypes": [g("iPhone SE (2nd generation)")]},
    ]
    erstes = waehle(erfunden)[0]
    assert erstes[0] == (375, 667) and erstes[2] == "iPhone SE (3rd generation)" and erstes[4].endswith("iOS-27-2"), erstes
    ohne = waehle([{**f, "supportedDeviceTypes": [x for x in f["supportedDeviceTypes"] if "SE" not in x["name"]]} for f in erfunden])
    assert ohne[0][2] == "iPhone 13 mini", ohne[0]
    print("Auswahl stimmt")


def simctl(*was):
    return subprocess.run(["xcrun", "simctl", *was], check=True, capture_output=True, text=True).stdout


if __name__ == "__main__":
    if "--probe" in sys.argv:
        probe()
        sys.exit()
    alle = waehle(json.loads(simctl("list", "runtimes", "--json"))["runtimes"])
    for (breite, hoehe), _, name, _, fassung in alle[:6]:
        print(f"{breite} x {hoehe}  {name}  {fassung.split('.')[-1]}", file=sys.stderr)
    for (breite, hoehe), _, name, typ, fassung in alle:
        try:
            kennung = simctl("create", "Kleinstes iPhone", typ, fassung).strip()
        except subprocess.CalledProcessError as fehler:
            print(f"{name} laesst sich nicht anlegen: {fehler.stderr.strip()}", file=sys.stderr)
            continue
        print(f"D2-SCHRIFT Geraet: {name}, {breite} x {hoehe}, {fassung.split('.')[-1]}", file=sys.stderr)
        print(kennung)
        sys.exit()
    sys.exit("Kein iPhone laesst sich anlegen")
