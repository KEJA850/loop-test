"""Rechnet nach, was Loops Automatik bei jedem Durchgang getan hätte, für beide Abgabearten („Nur Basalrate“ und „Automatischer Bolus“).

Nichts davon wurde abgegeben. Jeder Durchgang steht für sich: Er sagt, was die Automatik als Erstes getan hätte, wäre sie genau da eingeschaltet worden. **Nie zusammenzählen.**
Aus 2 IE Bedarf, der eine Stunde stehen bleibt, würden sonst 9,6 IE, denn der nächste Durchgang weiß nichts von der Empfehlung davor.
Darum gibt es hier absichtlich keine Funktion, die eine Menge über mehrere Durchgänge bildet.

Vorlage: DoseMath.swift:42-64, :114-123, :227-330, :392-525 (beide Abgabearten), LoopDataManager.swift:1809-1881 (Grenzen), :874-879 (unter 5 Minuten), InsulinMath.swift:17-52 (aktives Insulin)."""
from __future__ import annotations

import math
from bisect import bisect_left, bisect_right
from collections import Counter, namedtuple
from dataclasses import dataclass, replace
from datetime import datetime, timedelta

import auswertung as aw
import durchgaenge as dg
import loop_algo as la

ANTEIL = 0.4                                 # LoopConstants.bolusPartialApplicationFactor
HALBE_STUNDE = 0.5                           # so lange gilt eine Rate
AUF_005 = lambda v: math.floor(v / 0.05 + 1e-9) * 0.05      # so rundet der DASH ab
GLEICH = 0.0501                              # IE/h, so genau muss der PC Loops Rate treffen (Bauplan F10)
TIEF = 70

Empfehlung = namedtuple("Empfehlung", "lage rate plan bolus gebremst tief ende bolus_gebremst rate_bolus", defaults=(None,))
"""lage: aus | unter | bereich | ueber. rate: IE/h bei „Nur Basalrate“, bolus: IE bei „Automatischer Bolus“. gebremst, bolus_gebremst: was bei der jeweiligen Abgabeart mehr verhindert hat.
rate_bolus: IE/h bei „Automatischer Bolus“, höchstens der Plan. Aktives Insulin bremst dort nur den Bolus (DoseMath.swift:499-518)."""

Zeile = namedtuple("Zeile", "zeit ort zucker grund empfehlung insulin fehlten loop_rate genau")
"""zeit: Weltzeit, ort: Uhr vom iPhone. grund: warum es nicht ging. loop_rate: was Loop selbst wollte, in IE/h, und genau: dieselbe Rate vom PC vor dem Abrunden, beides nur für die Probe."""


def korrektur(kurve, ziel, isf, grenze, modell):
    """(lage, Einheiten, tiefster Wert, letzter Wert, unterer Rand vom Ziel am Ende), insulinCorrection in DoseMath.swift."""
    t0, dauer = kurve[0].zeit, modell.gesamtdauer
    faktor = la._gueltig(isf, t0).wert                                    # gilt zur Zeit des letzten Zuckerwerts, für die ganze Wirkung
    kleinster = letzter = noetig = None
    for p in kurve:
        seit = p.zeit - t0
        if seit < 0:
            continue
        if seit > dauer:
            break
        if p.wert < grenze:
            return "aus", 0.0, p.wert, p.wert, None
        letzter = p
        unten, oben = la._gueltig(ziel, p.zeit).wert
        gewirkt = max(la.DOUBLE_ULP, (1 - modell.rest(seit)) * faktor)
        if kleinster is None or p.wert < kleinster[0].wert:
            kleinster = (p, gewirkt)
        einheiten = (p.wert - la._zielwert(seit / dauer, grenze, (unten + oben) / 2)) / gewirkt
        if einheiten > 0 and (noetig is None or einheiten < noetig):
            noetig = einheiten
    (tief, gewirkt), am_tiefsten, am_ende = kleinster, la._gueltig(ziel, kleinster[0].zeit).wert, la._gueltig(ziel, letzter.zeit).wert
    if tief.wert < am_tiefsten[0] and letzter.wert < am_ende[0]:
        return "unter", (tief.wert - sum(am_tiefsten) / 2) / gewirkt, tief.wert, letzter.wert, am_ende[0]
    if letzter.wert > am_ende[1] and noetig is not None:
        return "ueber", noetig, tief.wert, letzter.wert, am_ende[0]
    return "bereich", 0.0, tief.wert, letzter.wert, am_ende[0]


def empfehlung(kurve, *, basal, isf, ziel, grenze, max_basal, max_bolus, insulin, modell, seit=300, runden=AUF_005) -> Empfehlung:
    """Was die Automatik jetzt täte. `kurve`: Loops Vorhersage ohne den Rest einer laufenden Rate, `insulin`: aktives Insulin, `seit`: Sekunden seit dem letzten Durchgang."""
    rund = runden or (lambda v: v)
    lage, einheiten, tief, ende, unten = korrektur(kurve, ziel, isf, grenze, modell)
    plan, spielraum = la._gueltig(basal, kurve[0].zeit).wert, 2 * max_bolus - insulin
    wunsch = max(0.0, einheiten / HALBE_STUNDE + (0 if lage == "aus" else plan))
    dazwischen = lage == "ueber" and tief < unten                        # fällt vorher unter den Bereich: nicht mehr als der Plan
    oben, gebremst = (plan, "zwischendurch unter dem Bereich") if dazwischen else (max_basal, "maximale Basalrate")
    if spielraum / HALBE_STUNDE + plan < oben:
        oben, gebremst = max(0.0, spielraum / HALBE_STUNDE + plan), "aktives Insulin"      # unter 0 geht keine Rate: Wollte Loop ohnehin 0, bremst hier nichts
    rate = max(0.0, rund(max(0.0, min(oben, wunsch))))
    teil = max(0.0, rund(einheiten * ANTEIL * min(1.0, max(0.0, seit) / 300)))
    hoechstens = 0.0 if dazwischen else max(0.0, rund(max(0.0, min(spielraum, max_bolus * ANTEIL))))
    warum_nicht = None if teil <= hoechstens + 1e-9 else "zwischendurch unter dem Bereich" if dazwischen else "aktives Insulin" if spielraum < max_bolus * ANTEIL else "maximaler Bolus"
    return Empfehlung(lage, plan if abs(rate - plan) < 1e-9 else rate, plan, min(teil, hoechstens), gebremst if wunsch > oben + 1e-9 else None, tief, ende, warum_nicht, plan if wunsch >= plan - 1e-9 else rund(wunsch))


def _begonnen(von, bis, zeit, modell) -> float:
    """Anteil einer Dosis, den Loop bis `zeit` schon mitzählt, in Stücken zu 5 Minuten (InsulinMath.swift:17-36). Was noch kommt, ist nicht aktiv."""
    dauer = bis - von
    return 1.0 if dauer <= 1.05 * la.RASTER else min(1.0, (math.floor((zeit - von + modell.verzug) / la.RASTER) + 1) * la.RASTER / dauer)


def aktives_insulin(dosen, basal, t, modell) -> float:
    """Wie Loop: der größere der zwei Nachbarwerte im 5-Minuten-Raster. `dosen` mit ihrem ganzen geplanten Ende."""
    netto = [d for d in la._netto_dosen(dosen, basal) if d[2] != 0]
    vorher = math.floor(t / la.RASTER) * la.RASTER
    return max(sum(e * (_begonnen(s, b, z, modell) - la._anteil_gewirkt(s, b, z, modell)) for s, b, e in netto if z >= s) for z in (vorher, vorher + la.RASTER))


def durchgaenge(d, ab=None, bis=None, grenzen=None) -> list:
    """Jeder Durchgang mit neuem Zuckerwert einmal, gerechnet nur mit dem, was Loop da kannte.

    `grenzen`: andere Werte ausprobieren (max_basal, max_bolus, grenze, bereich). An der Vorhersage ändern sie nichts (Bauplan F10)."""
    from app_daten import Rechner
    from kennzahlen import Uhr
    uhr = Uhr(d)
    if d.durchgaenge is None:
        raise ValueError("Die Datei hat keine Liste durchgaenge. Ohne sie weiß niemand, wann Loop gerechnet hat.")
    r, aus, letzter = Rechner(d), [], None
    fertig = [z.zeit for z in d.durchgaenge if z.grund in (None, "bolusInProgress")]      # diese Zeit merkt sich Loop, auch ohne neuen Wert (LoopDataManager.swift:498, :874-877)
    messzeiten = [z for z, _ in d.zucker]
    nach_zeit = sorted(((min(b.zeit for _, b in e.staende if b), max(b.zeit for _, b in e.staende if b), e) for e in d.alle), key=lambda x: x[0])
    for z in dg.neue(d.durchgaenge):
        fehlten = dg.fehlend(messzeiten, z, letzter)
        k = bisect_left(fertig, z.zeit)
        seit, letzter = (z.zeit - fertig[k - 1]).total_seconds() if k else 300, z.zucker_zeit
        if ab and z.zeit < ab or bis and z.zeit >= bis:
            continue
        aus.append(_einer(r, d, z, fehlten, seit, nach_zeit, grenzen or {}, uhr))
    return aus


def _einer(r, d, z, fehlten, seit, nach_zeit, grenzen, uhr):
    c, stand = z.zeit, r.stand(z.zeit, z.zeit)
    ort = uhr.ort(c)
    a = r.auswerter(stand)
    i = bisect_right(a.gz, aw._sek(z.zucker_zeit))
    zucker = a.gw[i - 1] if i else None
    grund = z.grund or ("glucoseTooOld" if c - z.zucker_zeit > dg.ZU_ALT else None)
    if grund:
        return Zeile(c, ort, zucker, grund, None, z.insulin, fehlten, None, None)
    if any(f.rechnung and f.trifft(c - timedelta(seconds=aw.DOSIS_VERLAUF) if f.nachlauf else c, c) for f in d.unlesbar):
        return Zeile(c, ort, zucker, "in der Datei nicht lesbar", None, z.insulin, fehlten, None, None)
    if not i or a.gz[i - 1] != aw._sek(z.zucker_zeit):
        return Zeile(c, ort, None, "Zuckerwert fehlt", None, z.insulin, fehlten, None, None)
    boli = [b for frueh, spaet, e in nach_zeit if frueh <= c and spaet >= c - timedelta(hours=26) for b in [e.damals(c)] if b and b.zeit <= c]
    pumpe = [p for x in d.pumpe if x.beginn <= c for p in [x.damals(c)] if p]
    pumpe = [replace(p, ende=min([q.beginn for q in pumpe if q.eingabe > p.eingabe and q.beginn >= p.beginn] + [p.ende or datetime.max])) for p in pumpe]
    pumpe = [replace(p, ende=None) if p.ende == datetime.max else p for p in pumpe]
    if r.sorte_gewechselt(c, pumpe):
        return Zeile(c, ort, zucker, "Insulin gewechselt", None, z.insulin, fehlten, None, None)
    a = a.mit(boli, [p.zeile(r.schluss) for p in pumpe], aw._sek(d.beginn), lambda zeit: r.auswerter(r.stand(zeit, c)))
    v = max(i - 1 - fehlten, 0) if fehlten else i
    a.gz, a.gw = a.gz[:v] + a.gz[max(v, i - 1):i], a.gw[:v] + a.gw[max(v, i - 1):i]
    t = a.trend_zeit = aw._sek(c)                                         # in diesem Moment rechnete Loop auch den Trend
    kurve = la.vorhersage(a.eingabe(t, rest="nie")).glukose
    w = dict(ziel=a.ziel, grenze=a.e.sicherheitsgrenze, max_basal=a.e.max_basal, max_bolus=a.e.max_bolus) | {k: v for k, v in grenzen.items() if k != "bereich"}
    if "bereich" in grenzen:
        w["ziel"] = [la.Abschnitt(-math.inf, math.inf, tuple(grenzen["bereich"]))]
    insulin = aktives_insulin(a.dosen(t, "ganz"), a.basal, t, a.e.modell)
    e, genau = (empfehlung(kurve, basal=a.basal, isf=a.isf, insulin=insulin, modell=a.e.modell, seit=seit, runden=r, **w) for r in (AUF_005, None))
    laeuft = next((p for p in pumpe if p.beginn <= c and (p.ende is None or p.ende > c)), None)
    steht = None if laeuft is None else "Pumpe stand" if laeuft.pause else "Rate von Hand"
    return Zeile(c, ort, zucker, steht, e, insulin, fehlten, _loops_rate(z, laeuft, e.plan, a.e.max_basal), genau.rate)


def _loops_rate(z, laeuft, plan, max_basal):
    """Leer ohne Grund heißt nicht „Plan“, sondern: Was gerade läuft, passt (DoseMath.swift:147-173). 0 mit Dauer 0 beendet, dann gilt der Plan."""
    if z.rate is None and laeuft is not None and not laeuft.pause:      # eine Pause zählt Loop hier nicht als Rate
        return laeuft.rate if laeuft.rate is not None else min(plan * laeuft.prozent / 100, max(plan, max_basal))
    if z.rate is None or z.dauer == 0:
        return plan
    return max(0.0, z.rate)                                               # unter 0 steht nur ohne Pumpe da, der Pod bekäme 0


def probe(zeilen) -> dict:
    """Trifft der PC die Rate, die Loop selbst aufschrieb? Läuft gerade eine Rate von Hand oder steht die Pumpe, zählt es nicht."""
    da = unterschied = [abs(x.genau - x.loop_rate) for x in zeilen if x.empfehlung and not x.grund]
    return {"verglichen": len(da), "gleich": sum(u <= GLEICH for u in unterschied), "groesster": round(max(unterschied), 2) if da else None}


def warum(grund) -> str:
    """Loops Fehlername in Worten."""
    name = grund.split(":")[0]
    if name == "glucoseTooOld" or grund == "missingDataError:glucose":
        return "kein frischer Zucker"
    return {"bolusInProgress": "ein Bolus lief noch", "pumpSuspended": "Pumpe stand", "Pumpe stand": "Pumpe stand", "Rate von Hand": "eine Rate von Hand lief", "Insulin gewechselt": "kurz nach einem Wechsel der Insulinsorte", "Zuckerwert fehlt": "der Zuckerwert fehlt in der Datei", "configurationError": "ein eingestellter Wert fehlte",
            "pumpDataTooOld": "keine frischen Daten von der Pumpe", "missingDataError": "Daten fehlten"}.get(name, f"anderer Grund ({grund})")


ARTEN = ("null", "weniger", "plan", "mehr", "nicht")


def zaehlung(zeilen, abgabeart="basal") -> dict:
    """Wie oft sie was getan hätte. Nur Anzahlen, keine Mengen."""
    stunden, grenze, gruende = [dict.fromkeys(ARTEN, 0) for _ in range(24)], Counter(), Counter()
    for x in zeilen:
        e = x.empfehlung
        if x.grund or e is None:
            art = "nicht"
            gruende[warum(x.grund or "unklar")] += 1
        else:
            mehr = e.bolus > 0 if abgabeart == "bolus" else e.rate > e.plan + 1e-9      # beim automatischen Bolus geht die Rate nur nach unten
            rate = e.rate_bolus if abgabeart == "bolus" and e.rate_bolus is not None else e.rate
            art = "mehr" if mehr else "null" if rate == 0 else "weniger" if rate < e.plan - 1e-9 else "plan"
            bremse = e.bolus_gebremst if abgabeart == "bolus" else e.gebremst
            if bremse:
                grenze[bremse] += 1
        stunden[x.ort.hour][art] += 1
    return {"alle": {a: sum(s[a] for s in stunden) for a in ARTEN}, "stunden": stunden, "grenze": dict(grenze.most_common()), "gruende": dict(gruende.most_common())}


# --- Die zwei Listen aus F10 ----------------------------------------------------
@dataclass
class Fall:
    tief_um: datetime                        # erster Wert unter 70
    tief: float                              # tiefster Wert in dieser Zeit
    von: datetime | None = None              # erster und letzter Durchgang, um den es geht
    bis: datetime | None = None
    anzahl: int = 0


def tiefe(zucker) -> list:
    """Zusammenhängende Zeiten unter 70 mg/dL: [Zeiten, tiefster Wert]. Gezählt wird der gerundete Wert, den sie auch sieht."""
    aus = []
    for z, w in zucker:
        if round(w) < TIEF:
            if aus and z - aus[-1][0][-1] <= timedelta(minutes=16):
                aus[-1][0].append(z); aus[-1][1] = min(aus[-1][1], w)
            else:
                aus.append([[z], w])
    return aus


def liste_mehr(zeilen, zucker, bolus=False) -> list:
    """Hätte mehr gegeben als der Plan, und der Zucker war in den 2 Stunden danach unter 70. Das heißt nicht, dass es falsch gewesen wäre: Sie hätte ja alle 5 Minuten neu gerechnet."""
    faelle, t = {}, tiefe(zucker)
    alle = sorted((z, i) for i, (zeiten, _) in enumerate(t) for z in zeiten)
    for x in zeilen:
        e = x.empfehlung
        if e is None or x.grund or not (e.bolus > 0 if bolus else e.rate > e.plan + 1e-9):
            continue
        k = bisect_right(alle, (x.zeit, math.inf))
        if k < len(alle) and alle[k][0] - x.zeit <= timedelta(hours=2):
            i = alle[k][1]
            f = faelle.setdefault(i, Fall(t[i][0][0], t[i][1], x.zeit))
            f.bis, f.anzahl = x.zeit, f.anzahl + 1
    return [faelle[i] for i in sorted(faelle)]


def liste_nicht_gesenkt(zeilen, zucker) -> list:
    """Zucker unter 70, und in der Stunde davor hätte sie nicht gesenkt."""
    aus, zeiten = [], [x.zeit for x in zeilen]
    for z, tief in tiefe(zucker):
        davor = [x for x in zeilen[bisect_left(zeiten, z[0] - timedelta(hours=1)):bisect_left(zeiten, z[0])] if x.empfehlung and not x.grund]
        if davor and not any(x.empfehlung.rate < x.empfehlung.plan - 1e-9 for x in davor):
            aus.append(Fall(z[0], tief, davor[0].zeit, davor[-1].zeit, len(davor)))
    return aus


def nicht_beurteilt(zeilen, zucker, stunden=1) -> list:
    """Beginn jeder Zeit unter 70, vor der so viele Stunden lang kein Durchgang zählt. Was sie getan hätte, weiß dann niemand."""
    da = [x.zeit for x in zeilen if x.empfehlung and not x.grund]
    return [z[0] for z, _ in tiefe(zucker) if bisect_left(da, z[0]) == bisect_left(da, z[0] - timedelta(hours=stunden))]
