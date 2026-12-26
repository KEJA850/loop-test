"""Loops Durchgänge aus der Datendatei (DATENFORMAT.md, `durchgaenge`): wann Loop gerechnet hat und welche Zuckerwerte es da kannte.

Ohne neuen Wert rechnet Loop nicht, und nachgelieferte Werte stoßen keinen eigenen Durchgang an (DeviceDataManager.swift:1023-1034). Eine Funklücke ist darum der Abstand zwischen zwei Zeilen."""
from __future__ import annotations

from bisect import bisect_left, bisect_right
from dataclasses import dataclass
from datetime import datetime, timedelta

FENSTER = timedelta(hours=2)                 # so weit zurück zählt `bekannt`, LoopCoreConstants.swift:23
RAND = timedelta(seconds=3)                  # `bekannt` zählt Loop kurz vor `zeit`
ZU_ALT = timedelta(minutes=15)               # danach rechnet Loop nicht mehr mit einem Wert
LUECKE = timedelta(minutes=16)               # Abstand zweier Durchgänge, ab da eine Funklücke. Eine Minute mehr, denn zwei fehlende Werte sind mit etwas Versatz schon 15
RECHTZEITIG = timedelta(minutes=10)
VERGESSEN = timedelta(hours=11)              # was so lange her ist, ändert Loops Rechnung nicht mehr: Essen zählt 10,5 Stunden zurück
STELLEN = ("zeit", "zucker_zeit", "grund", "rate", "dauer", "ende", "tief", "insulin_aktiv", "essen_aktiv", "bekannt")


@dataclass(frozen=True)
class Durchgang:
    zeit: datetime                           # Weltzeit
    zucker_zeit: datetime | None
    grund: str | None
    rate: float | None                       # IE/h, ohne Pumpe auch unter 0, das heißt 0; leer ohne Grund heißt: Was gerade läuft, passt
    dauer: float | None                      # Minuten; 0 und 0 heißt: zurück zum normalen Plan
    ende: float | None
    tief: float | None
    insulin: float | None
    essen: float | None
    bekannt: int | None


def lies(zeilen, zeit) -> tuple:
    """(Durchgänge nach Zeit, jeder einmal; wie viele Zeilen nicht lesbar waren; wo etwas fehlt). `zeit` macht aus dem Text Weltzeit."""
    je_zeit, kaputt, leer = {}, 0, {}
    for z in zeilen:
        try:
            if not isinstance(z, list) or len(z) != len(STELLEN):
                raise ValueError
            zahlen = [None if v is None else float(v) for v in z[3:]]
            if any(isinstance(v, bool) for v in z) or any(v is not None and not abs(v) < 1e5 for v in zahlen) or (z[3] is None) != (z[4] is None) or not (z[2] is None or isinstance(z[2], str)):
                raise ValueError
            d = Durchgang(zeit(z[0]), None if z[1] is None else zeit(z[1]), z[2], *zahlen[:-1], None if zahlen[-1] is None else int(zahlen[-1]))
        except Exception:
            kaputt += 1
            continue
        je_zeit.setdefault(d.zeit, d)
    for d in je_zeit.values():
        fehlt = [n for n, w in (("ende", d.ende), ("tief", d.tief)) if w is None and d.grund is None]
        fehlt += [n for n, w in (("insulin_aktiv", d.insulin), ("essen_aktiv", d.essen)) if w is None and d.grund is None]
        fehlt += ["bekannt"] * (d.bekannt is None and d.zucker_zeit is not None) + ["zucker_zeit"] * (d.zucker_zeit is None and d.grund is None)
        for n in fehlt:
            leer[n] = leer.get(n, 0) + 1
    return [je_zeit[z] for z in sorted(je_zeit)], kaputt, leer


def neue(zeilen) -> list:
    """Nur Durchgänge mit einem neuen Zuckerwert. Ohne ihn hat Loop nichts Neues: Nach einem App-Start rechnet es mit dem alten Wert, sonst wiederholt es die alte Empfehlung (LoopDataManager.swift:1167-1176)."""
    aus, letzter = [], None
    for d in zeilen:
        if d.zucker_zeit is not None and (letzter is None or d.zucker_zeit > letzter):
            aus.append(d)
            letzter = d.zucker_zeit
    return aus


def fehlend(werte, d, davor=None) -> int:
    """So viele Werte direkt vor dem letzten kannte Loop in diesem Durchgang noch nicht. `werte`: alle Messzeiten der Datei, sortiert. `davor`: letzter Wert, den es vorher schon kannte."""
    bis = bisect_right(werte, d.zucker_zeit)
    if d.bekannt is None or not bis:
        return 0
    n = max(0, bis - bisect_left(werte, d.zeit - FENSTER) - d.bekannt)
    if n and d.bekannt <= 1 + bisect_left(werte, d.zeit - FENSTER) - bisect_left(werte, d.zeit - FENSTER - RAND):      # im ganzen Fenster nur der neue: Die Lücke reicht weiter zurück
        n = bis - 1 - (bisect_right(werte, davor) if davor else bisect_left(werte, d.zeit - FENSTER))
    return max(0, min(n, bis - 1))


def unbekannt(werte, zeilen) -> list:
    """Je Durchgang (Werte bis zum letzten, die Loop da vielleicht noch nicht kannte; davon die wahrscheinlichen; wie viele Werte bis dahin gemessen waren). Was Loop einmal kannte, kennt es weiter. `bekannt` zählt nur 2 Stunden zurück und nennt keine Zeiten."""
    aus, offen, i = [], [], 0
    for d in zeilen:
        if d.zucker_zeit is not None:
            j = bisect_right(werte, d.zucker_zeit)
            offen, i = [*offen, *werte[i:max(i, j - (j > 0 and werte[j - 1] == d.zucker_zeit))]], max(i, j)
            ab, offen = d.zeit - FENSTER, [z for z in offen if z > d.zeit - VERGESSEN]
            nah = [z for z in offen if z >= ab]
            fehlen, hoechstens = (j - bisect_left(werte, ab - r) - (d.bekannt or 0) for r in (timedelta(0), RAND))
            if nah and d.bekannt is not None and hoechstens <= 0:      # alles aus den 2 Stunden ist da, dann kam auch, was davor fehlte
                offen, nah = [], []
            wahrscheinlich = nah[-fehlen:] if 0 < fehlen < len(nah) else offen
        else:
            wahrscheinlich = offen
        aus.append((tuple(offen), tuple(wahrscheinlich), i))
    return aus


def ankunft(werte, zeilen) -> list:
    """Je Messzeit der Durchgang, bei dem Loop den Wert zum ersten Mal kannte, oder None."""
    aus, offen, i, davor = [None] * len(werte), [], 0, None
    for d in zeilen:
        if d.zucker_zeit is None:
            continue
        j = bisect_right(werte, d.zucker_zeit)
        n = fehlend(werte, d, davor)
        noch_nicht = range(j - 1 - n, j - 1)
        kandidaten, offen = [*offen, *range(i, j)], []
        for k in kandidaten:
            if k in noch_nicht:
                offen.append(k)
            else:
                aus[k] = d.zeit
        i = max(i, j)
        if not offen:
            davor = d.zucker_zeit
    return aus


def luecken(zeilen, bis=None, ab=None) -> list:
    """(von, bis): Zeiten, in denen Loop mehr als 16 Minuten keinen neuen Wert bekam. `ab`: Testbeginn, `bis`: Zeit des Sendens. Damit zählt auch, was vor der ersten Zeile fehlt und was beim Senden noch offen ist."""
    n = ([ab] if ab else []) + [d.zeit for d in neue(zeilen)] + ([bis] if bis else [])
    return [(a, b) for a, b in zip(n, n[1:]) if b - a > LUECKE]


def luecken_geteilt(werte, zeilen, bis=None, ab=None) -> tuple:
    """(Funklücken, stumme). Aus einer stummen kamen auch später keine Werte, etwa beim Sensorwechsel oder weil die App nicht lief, das sieht in der Datei gleich aus. Nach einer Funklücke liefert der Sensor sie nach.

    Stumm heißt: Auch in `werte` fehlt mehr als 16 Minuten lang alles, und ohne dieses Loch wären es höchstens 15 Minuten. Die ersten Werte des neuen Sensors dürfen also etwas später kommen.
    Funklücke heißt sie auch, wenn die Datei nichts darüber sagt: Sie ist beim Senden noch offen, oder die Zuckerwerte davor oder danach fehlen, weil Loops Datenbank neu angefangen hat."""
    da = lambda t: (i := bisect_right(werte, t)) > 0 and t - werte[i - 1] <= LUECKE
    funk, stumm = [], []
    for a, b in luecken(zeilen, bis, ab):
        punkte = [a, *werte[bisect_right(werte, a):bisect_right(werte, b)]]
        loch = max((y - x for x, y in zip(punkte, punkte[1:])), default=b - a)
        (stumm if b != bis and da(b) and (a == ab or da(a)) and loch > LUECKE and b - a - loch <= ZU_ALT else funk).append((a, b))
    return funk, stumm


def ueberblick(werte, zeilen, tag, soll, tage, bis=None, ab=None, fehlt_bis=None) -> dict:
    """Für den Bericht. `tag(zeit)` gibt den Kalendertag, `soll` je Tag die Zahl der erwarteten Werte, `tage` die Tage, die zählen, `ab` den Testbeginn, `bis` die Zeit des Sendens. Vor `fehlt_bis` fehlen die Werte in der Datei, Loop hatte sie aber."""
    l, stumm = luecken_geteilt(werte, zeilen, bis, ab)          # mit dem, was wirklich in der Datei steht
    if fehlt_bis:
        werte = sorted({*werte, *(d.zucker_zeit for d in neue(zeilen) if (ab is None or d.zucker_zeit >= ab) and d.zucker_zeit < fehlt_bis)})
    an = ankunft(werte, zeilen)
    ende = bis or zeilen and zeilen[-1].zeit                    # was kurz davor kam, hatte noch keinen Durchgang
    puenktlich, spaet = {}, 0
    for w, a in zip(werte, an):
        if not zeilen or (w < ende - RECHTZEITIG if a is None else a - w > RECHTZEITIG):
            spaet += 1
        else:
            puenktlich[tag(w)] = puenktlich.get(tag(w), 0) + 1
    minuten = [(b - a).total_seconds() / 60 for a, b in l]
    laengste = max(range(len(l)), key=lambda i: minuten[i]) if l else None
    gruende = {}
    for d in zeilen:
        if d.grund:
            gruende[d.grund] = gruende.get(d.grund, 0) + 1
    summe = sum(soll[t] for t in tage)
    return {"zahl": len(zeilen), "neue": len(neue(zeilen)), "nachgekommen": spaet, "luecken": len(l), "luecken_minuten": round(sum(minuten)), "laengste_minuten": round(minuten[laengste]) if l else 0,
            "laengste_ab": l[laengste][0] if l else None, "offen": bool(l) and l[laengste][1] == bis, "stumm": len(stumm), "stumm_minuten": round(sum((b - a).total_seconds() / 60 for a, b in stumm)),
            "stumm_laengste": round(max(((b - a).total_seconds() / 60 for a, b in stumm), default=0)), "stumm_ab": max(stumm, key=lambda x: x[1] - x[0])[0] if stumm else None, "rechtzeitig": round(100 * sum(min(soll[t], puenktlich.get(t, 0)) for t in tage) / summe) if summe else None,
            "tage_spaet": [t.isoformat() for t in tage if puenktlich.get(t, 0) < soll[t] / 2], "gruende": gruende}
