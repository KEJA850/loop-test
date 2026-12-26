"""T6a, Prüfung 4: Liest das PC-Programm die Datendatei, die der Paket-Test geschrieben hat? Aufruf in ws: datei_pruefen.py <Ordner mit app_daten.py> <datei.json>
Rot bei jedem Hinweis, denn die Datei aus dem Test muss ganz sauber sein, mit jedem Feld und jeder Zeit wie in DATENFORMAT.md (T26)."""
import sys
from pathlib import Path
ordner, datei = Path(sys.argv[1]), Path(sys.argv[2]); sys.path.insert(0, str(ordner))
import app_daten
if not datei.is_file(): sys.exit(f"::error::Der Paket-Test hat keine Datendatei geschrieben: {datei.as_posix()}")
try: d = app_daten.lies(datei.read_text(encoding="utf-8"))
except Exception as e: sys.exit(f"::error::Datendatei aus dem Paket-Test nicht lesbar: {type(e).__name__} {e}")
weg = list(d.hinweise)
# In erfundenen Dateien übergeht das PC-Programm die Zeiten. Der Test muss sich darum so ausweisen wie die echte App
if d.kopf.get("fassung") == "ERFUNDEN" or d.kopf.get("bau") == "Vorlage": weg.append("Sie weist sich als erfunden aus, so prüft das PC-Programm ihre Zeiten nicht. Bei `app` muss dasselbe stehen wie in der App")
for h in weg: print(f"::error::Datendatei aus dem Paket-Test: {h}")
if not weg: print("Prüfung 4: Das PC-Programm liest die Datendatei ohne einen Hinweis")
sys.exit(bool(weg))
