"""Kommt jede Zahl aus Loops Durchgaengen gleich am PC an? Aufruf: durchgaenge_vergleichen.py <Ordner aus testFuerDenPC> <loop-auswertung>

In roh.json stehen Loops ungerundete Zahlen. Daraus rechnet dieses Skript selbst nach DATENFORMAT.md, was in der Datei stehen muss,
und vergleicht es mit dem, was das echte PC-Programm liest."""
import json
import sys
from datetime import datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

sys.dont_write_bytecode = True
ordner, pc = Path(sys.argv[1]), sys.argv[2]
sys.path.insert(0, pc)
import app_daten as ad  # noqa: E402

roh, text = json.loads((ordner / "roh.json").read_text("utf-8")), (ordner / "datei.json").read_text("utf-8")
d = ad.lies(text)
zeilen = {z[0]: z for z in json.loads(text)["durchgaenge"]}
zahlen = knapp = 0


def zeit_gleich(was, sekunden, ist):
    """Auf Tausendstel abgeschnitten, nie aufgerundet. Ein Tausendstel davon ist frei, denn eine Kommazahl kennt die Zeit nur fast genau."""
    global zahlen
    zahlen += 1
    if sekunden is None or ist is None:
        if sekunden is not ist:
            sys.exit(f"{was}: soll {sekunden}, ist {ist}")
        return
    rest = Decimal(sekunden) * 1000 - (ist - datetime(2001, 1, 1)) // timedelta(milliseconds=1)
    if not Decimal("-0.0012") <= rest < Decimal("0.9992"):
        sys.exit(f"{was}: {rest} Tausendstel daneben, ist {ist}")


def rund(x, n):
    return None if x is None else float(Decimal(x).quantize(Decimal(1).scaleb(-n), ROUND_HALF_UP))


def gleich(was, soll, ist, stellen=None, genau=None):
    """Genau auf der Grenze zweier Rundungen darf es die andere sein."""
    global zahlen, knapp
    zahlen += 1
    if soll == ist:
        return
    if None not in (stellen, soll, ist) and abs(Decimal(genau) - Decimal(str(ist))) <= Decimal(5).scaleb(-stellen - 1) + Decimal("1e-9"):
        knapp += 1
        return
    sys.exit(f"{was}: soll {soll}, ist {ist}")


assert len(d.durchgaenge) == len(roh), f"{len(d.durchgaenge)} statt {len(roh)} Durchgaenge"
schlecht = [h for h in d.hinweise if "nicht lesbar" in h or "Nachkommastellen" in h or "nicht kennt" in h]
assert not schlecht, schlecht
for r, ist in zip(sorted(roh, key=lambda r: r["zeit"]), d.durchgaenge):
    wo, fehler, z = str(ist.zeit), r["fehler"], r["abstand"]
    grund = "bolusInProgress" if "bolusInProgress" in r["warnungen"] else None
    if fehler:
        grund = fehler[0][0] + (":" + fehler[0][1] if fehler[0][0] in ("missingDataError", "configurationError") else "")
    zeit_gleich(wo + " zeit", r["zeit"], ist.zeit)
    ort = (ist.zeit + timedelta(seconds=z)).isoformat(timespec="milliseconds") + f"{'-' if z < 0 else '+'}{abs(z) // 3600:02}:{abs(z) // 60 % 60:02}"
    assert ort in zeilen, f"{wo}: {ort} steht nicht in der Datei"
    assert len(zeilen[ort]) == 10, zeilen[ort]
    zeit_gleich(wo + " zucker_zeit", r["zucker"][-1] if r["zucker"] else None, ist.zucker_zeit)
    gleich(wo + " bekannt", len(r["zucker"]) or None, ist.bekannt)
    gleich(wo + " grund", grund, ist.grund)
    v = r["vorhersage"] if grund in (None, "bolusInProgress") else []
    umgestellt = grund is None and r["rate"] is not None
    for name, soll, stellen in (
        ("rate", r["rate"] if umgestellt else None, 4), ("dauer", r["sekunden"] / 60 if umgestellt else None, 4),
        ("ende", v[-1] if v else None, 1), ("tief", min(v) if v else None, 1), ("insulin", r["insulin"], 3), ("essen", r["essen"], 1),
    ):
        gleich(f"{wo} {name}", rund(soll, stellen), getattr(ist, name), stellen, soll)
print(f"{len(roh)} Durchgaenge, {zahlen} Angaben gleich, {knapp} davon genau auf der Rundungsgrenze")
