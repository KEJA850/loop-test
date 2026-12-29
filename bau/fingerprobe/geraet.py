"""Sucht ein iPhone für die Fingerprobe aus und legt es an. Gibt seine Kennung aus.

python3 geraet.py <neueste|aelteste> <klein|mittel|gross>
python3 geraet.py --probe   prüft nur die Auswahl, mit erfundenen Angaben, ohne Mac

Genommen wird, was der Mac hat. Was er hat, steht auf der Fehlerausgabe.
"""
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

AELTESTES_IOS = (17, 0)     # wie IPHONEOS_DEPLOYMENT_TARGET in projekt_machen.py
MITTE = 393


def groesse(geraet):
    """Breite und Höhe in Punkten, sonst leer."""
    try:
        angaben = plistlib.loads((Path(geraet["bundlePath"]) / "Contents/Resources/profile.plist").read_bytes())
        mal = float(angaben["mainScreenScale"])
        return tuple(sorted((round(angaben["mainScreenWidth"] / mal), round(angaben["mainScreenHeight"] / mal))))
    except (KeyError, OSError, ValueError, ZeroDivisionError, plistlib.InvalidFileException):
        return None


def nummer(text):
    return tuple(int(z) for z in re.findall(r"\d+", text))


def waehle(fassungen, welche, wie, xcode, groesse=groesse):
    """Alle, die passen, das beste zuerst: (Breite, Höhe), Name, Kennung des Geräts, Kennung der Fassung.

    xcode: die Fassung, die dieses Xcode baut. Ein Xcode kann keine App auf ein iOS bringen, das eine Hauptnummer weiter ist."""
    moeglich = []
    for f in fassungen:
        # Manche Fassung gehört einem einzigen Gerät. Deren Name endet nicht mit der Nummer.
        if f.get("isAvailable") and re.search(r"SimRuntime\.iOS-\d+(-\d+)+$", f["identifier"]) and AELTESTES_IOS <= nummer(f["version"]) and nummer(f["version"])[0] <= xcode[0]:
            moeglich.append(f)
    moeglich.sort(key=lambda f: nummer(f["version"]), reverse=welche == "neueste")
    if not moeglich:
        return []
    fassung = moeglich[0]
    alle = [(g, t) for t in fassung.get("supportedDeviceTypes", []) if re.match(r"iPhone (SE|\d+)", t["name"]) and (g := groesse(t))]
    schluessel = {"klein": lambda p: (p[0], p[1]["name"]), "gross": lambda p: ((-p[0][0], -p[0][1]), p[1]["name"]), "mittel": lambda p: (abs(p[0][0] - MITTE), [-z for z in nummer(p[1]["name"])[:1]], p[1]["name"])}[wie]
    return [(g, t["name"], t["identifier"], fassung["identifier"]) for g, t in sorted(alle, key=schluessel)]


def probe():
    masse = {"iPhone SE (3rd generation)": (375, 667), "iPhone 17": (402, 874), "iPhone 16": (393, 852), "iPhone 15": (393, 852), "iPhone 17 Pro Max": (440, 956), "iPhone 18 Pro Max": (440, 956), "iPhone 99": None}
    typen = [{"name": n, "identifier": "typ." + n} for n in [*masse, "iPhone Klapp", "iPad mini"]]
    def f(name, version, geht=True, typen=typen):
        return {"identifier": "com.apple.CoreSimulator.SimRuntime." + name, "version": version, "isAvailable": geht, "supportedDeviceTypes": typen}
    fassungen = [f("iOS-26-5", "26.5"), f("iOS-27-2", "27.2"), f("iOS-27-2-iPhone19-4", "27.3"), f("iOS-28-0", "28.0"), f("iOS-16-4", "16.4"), f("iOS-18-5", "18.5"), f("iOS-17-5", "17.5", geht=False), f("watchOS-27-0", "27.0")]
    def erstes(welche, wie, xcode=(27, 1)):
        g, name, _, fassung = waehle(fassungen, welche, wie, xcode, lambda t: masse.get(t["name"]))[0]
        return g, name, fassung.split(".")[-1]
    assert erstes("neueste", "klein") == ((375, 667), "iPhone SE (3rd generation)", "iOS-27-2")
    assert erstes("neueste", "mittel") == ((393, 852), "iPhone 16", "iOS-27-2"), erstes("neueste", "mittel")
    assert erstes("aelteste", "gross") == ((440, 956), "iPhone 17 Pro Max", "iOS-18-5")
    assert erstes("neueste", "mittel", (18, 5))[2] == "iOS-18-5"
    assert waehle(fassungen, "neueste", "klein", (17, 0), lambda t: None) == []
    print("Auswahl stimmt")


def xcrun(*was):
    return subprocess.run(["xcrun", *was], check=True, capture_output=True, text=True).stdout


if __name__ == "__main__":
    if "--probe" in sys.argv:
        probe()
        sys.exit()
    fassungen = json.loads(xcrun("simctl", "list", "runtimes", "--json"))["runtimes"]
    print("Da ist: " + ", ".join(sorted(f["name"] for f in fassungen if f.get("isAvailable") and "iOS" in f["name"])), file=sys.stderr)
    for (breite, hoehe), name, typ, fassung in waehle(fassungen, sys.argv[1], sys.argv[2], nummer(xcrun("--sdk", "iphonesimulator", "--show-sdk-version"))):
        try:
            kennung = xcrun("simctl", "create", "Fingerprobe", typ, fassung).strip()
        except subprocess.CalledProcessError as fehler:
            print(f"{name} lässt sich nicht anlegen: {fehler.stderr.strip()}", file=sys.stderr)
            continue
        print(f"Genommen: {name}, {breite} x {hoehe}, {fassung.split('.')[-1]}", file=sys.stderr)
        print(kennung)
        sys.exit()
    sys.exit("Kein iPhone lässt sich anlegen")
