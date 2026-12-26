"""Baut den Bericht als eine einzelne HTML-Datei, die ohne Internet funktioniert."""
from __future__ import annotations

import json
from pathlib import Path

from auswertung import NOCH_IM_SINKEN
from einlesen import MGDL_JE_MMOL

TAGESZEITEN = (("Nacht", 0, 5), ("Morgen", 5, 10), ("Mittag", 10, 15), ("Nachmittag", 15, 17), ("Abend", 17, 22),
               ("Nacht", 22, 24))
REIHENFOLGE = ("Morgen", "Mittag", "Nachmittag", "Abend", "Nacht")


def tageszeit(zeit):
    return next(name for name, von, bis in TAGESZEITEN if von <= zeit.hour < bis)


def _mittel(werte):
    return round(sum(werte) / len(werte), 2)


def html(ergebnis, mmol, notizen=None) -> str:
    def g(wert):
        return None if wert is None else round(wert / MGDL_JE_MMOL, 1) if mmol else round(wert)

    alle = ergebnis.ereignisse
    zahl = lambda urteil: sum(x.urteil == urteil for x in alle)
    zeiten = []
    for name in REIHENFOLGE:
        gruppe = [x for x in alle if x.loop is not None and x.zaehlt and tageszeit(x.zeit) == name]
        if gruppe:
            zeiten.append({"name": name, "anzahl": len(gruppe), "gegeben": _mittel([x.gegeben for x in gruppe]),
                           "loop": _mittel([x.loop for x in gruppe]),
                           **{k: sum(x.ergebnis == k for x in gruppe) for k in ("zu wenig", "passt", "zu viel")},
                           "im_sinken": sum(x.hinweis == NOCH_IM_SINKEN for x in gruppe)})
    daten = {
        "einheit": "mmol/L" if mmol else "mg/dL", "bereich": [g(70), g(180)], "hinweise": ergebnis.hinweise, "notizen": notizen, "app": ergebnis.app,
        "uebersicht": {"gesamt": len(alle), "bewertbar": sum(x.urteil is not None for x in alle),
                       "loop_zu_viel": zahl("loop zu viel"), "loop_zu_wenig": zahl("loop zu wenig"),
                       "loop": zahl("loop besser"), "gleich": zahl("gleich"), "eigene": zahl("eigene passte"),
                       "im_sinken": sum(x.hinweis == NOCH_IM_SINKEN for x in alle)},
        "tageszeiten": zeiten,
        "ereignisse": [{"id": x.zeit.strftime("%Y-%m-%dT%H:%M"), "tageszeit": tageszeit(x.zeit), "art": x.art,
                        "gramm": x.gramm, "gegeben": x.gegeben, "loop": x.loop, "grund": x.grund,
                        "zucker": g(x.zucker), "tief": g(x.tief), "ende": g(x.ende), "ergebnis": x.ergebnis,
                        "vergleich": x.vergleich, "urteil": x.urteil, "hinweis": x.hinweis, "note": x.note, "nachgerechnet": x.nachgerechnet,
                        "mit_loop_tief": g(x.mit_loop_tief if x.mit_loop_tiefster is None else x.mit_loop_tiefster), "mit_loop_ende": g(x.mit_loop_ende),
                        "verlauf": [[m, g(w)] for m, w in x.verlauf]} for x in alle],
    }
    text = json.dumps(daten, ensure_ascii=False).replace("<", "\\u003c")
    return Path(__file__).with_name("vorlage.html").read_text(encoding="utf-8").replace("%%DATEN%%", text)
