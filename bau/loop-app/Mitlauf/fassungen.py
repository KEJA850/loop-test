"""Was in jeder Fassung gelten muss (T2, T3, F2), und welche Fassungen es in diesem Stand gibt (T0). Tor 2, Tor 3 und die Vorprüfung lesen es von hier, nicht aus den Fassung-Dateien, sonst prüften die sich selbst.
Aufruf: fassungen.py [zweig], nennt die Fassungen oder den Stand. Das lesen vorpruefung.sh und schritt_neu.sh

Zwei Stände (kontrolle/zwei-projekte.md), welcher es ist, steht in Mitlauf/stand.txt: mitlauf ist öffentlich, dort liegen von der fertigen App nur Platzhalter. fertig hat sie selbst dabei und ist nur privat.
Ziehen die Platzhalter einmal dorthin um, gibt es bei mitlauf nur noch test und pruef. In jedem anderen Stand, und auch wenn keiner dasteht, gelten immer alle vier, und was fehlt, ist rot."""
import sys
from pathlib import Path

MITLAUF = Path(__file__).resolve().parent
OEFFENTLICHER_ZWEIG = "mitlauf"
# Was von der fertigen App bei mitlauf als Platzhalter liegt und mit dem Stand fertig umzieht. Muster ab dem Ordner über Mitlauf
PLATZHALTER = ("Mitlauf/Fertig", "Mitlauf/Tests/Fertig", "Mitlauf/Fassung-fertig*", "Mitlauf/erwartet-fertig*")
KEIN_FERN = {"REMOTE_COMMANDS_DISABLED", "OBSERVE_HEALTH_KIT_SAMPLES_FROM_OTHER_APPS_DISABLED"}
TEST = {"TESTFASSUNG", "SIRI_DISABLED", "AUTOMATIC_BOLUS_DISABLED", "FEATURE_OVERRIDES_DISABLED", "INCLUDE_SERVICES_IN_SETTINGS_DISABLED",
        "DEV_BRANCH_WARNING_DISABLED", "MISSED_MEAL_NOTIFICATIONS_DISABLED"} | KEIN_FERN
FERTIG = {"VOLLFASSUNG", "SIRI_DISABLED", "EXPERIMENTAL_FEATURES_ENABLED", "ENTRY_DELETION_DISABLED"} | KEIN_FERN
SCHALTER = {"test": TEST, "pruef": TEST | {"PRUEFBAU"}, "fertig": FERTIG | {"AUTOMATIK_GESPERRT"}, "fertig-automatik": FERTIG}
LOOP_TEST = {"kennung": "looptest", "name": "Loop Test", "adresse": "looptest", "symbol": "AppIconTest"}
LOOP = {"kennung": "loopkit", "name": "Loop", "adresse": "Loop", "symbol": "AppIcon"}
AUSWEIS = {"test": LOOP_TEST, "pruef": LOOP_TEST, "fertig": LOOP, "fertig-automatik": LOOP}


def zweig():
    """Fehlt die Datei, ist es leer, und damit gilt das Strengere."""
    p = MITLAUF / "stand.txt"
    return p.read_text(encoding="utf-8").strip() if p.is_file() else ""


# Nur bei mitlauf, und nur wenn dort gar kein Platzhalter mehr liegt. Fehlt bloß einer, bleibt es bei vier, und die Prüfungen melden ihn
NUR_TEST = zweig() == OEFFENTLICHER_ZWEIG and not any(any(MITLAUF.parent.glob(muster)) for muster in PLATZHALTER)
if NUR_TEST:
    for f in ("fertig", "fertig-automatik"):
        del SCHALTER[f], AUSWEIS[f]

if __name__ == "__main__":
    print(zweig() if sys.argv[1:] == ["zweig"] else " ".join(SCHALTER))
