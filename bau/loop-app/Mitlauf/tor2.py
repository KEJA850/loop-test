"""Tor 2 (T6): Steht in Loop und im Widget genau der Schalter, der zur Auswahl gehört? Aufruf in ws auf dem Mac: tor2.py <Fassung> <Release|Debug>
Fragt Xcode selbst (xcodebuild -showBuildSettings), nach projekt_vorbereiten.py und vor dem Bau. Ausgang 1 = Fehler."""
import re, shutil, subprocess, sys
from fassungen import SCHALTER, AUSWEIS
fassung, konfig = sys.argv[1:3]; weg = []
if fassung not in SCHALTER: raise SystemExit(f"::error::unbekannte Fassung: {fassung}")
for ziel in ("Loop", "Loop Widget Extension"):
    r = subprocess.run([shutil.which("bash"), "-c", 'xcodebuild "$@"', "-", "-showBuildSettings", "-project", "Loop/Loop.xcodeproj", "-target", ziel, "-configuration", konfig], capture_output=True, text=True, encoding="utf-8")
    e = dict(re.findall(r"^    (\w+) = (.*)$", r.stdout, re.M))
    if r.returncode or "PRODUCT_BUNDLE_IDENTIFIER" not in e: weg.append(f"{ziel}: Xcode nennt keine Einstellungen. {r.stderr.strip()[-200:]}"); continue
    ist = set(e.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "").split()); soll = SCHALTER[fassung] | ({"DEBUG"} if konfig == "Debug" else set())
    if ist != soll: weg.append(f"{ziel}: Schalter passen nicht zu {fassung}. Fehlt: {' '.join(sorted(soll - ist)) or 'nichts'}. Zu viel: {' '.join(sorted(ist - soll)) or 'nichts'}")
    if f".{AUSWEIS[fassung]['kennung']}" not in e["PRODUCT_BUNDLE_IDENTIFIER"]: weg.append(f"{ziel}: Kennung {e['PRODUCT_BUNDLE_IDENTIFIER']} passt nicht zu {fassung}")
for w in weg: print(f"::error::{w}")
if not weg: print(f"Tor 2: Loop und Widget haben genau die Schalter von {fassung} ({konfig})")
sys.exit(bool(weg))
