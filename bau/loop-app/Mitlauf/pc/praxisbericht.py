"""Der Bericht fürs Diabetesteam als druckbare Seiten und PDF. Alle Zahlen kommen aus kennzahlen.py, hier wird nur gezeichnet.

    python praxisbericht.py [Ordner] [--tage 14] [--umstaende] [--automatik] [--nicht-oeffnen]

Aussehen, Reihenfolge und Texte sind dieselben wie in der fertigen App (fertige-app-vorschau/app.html, `BERICHT` und `papier`), damit die Praxis im Test und danach denselben Bericht sieht. Anders ist nur, was im Test anders ist.
Keine Deutung, kein Rat, keine Blattnummern. Was die Automatik getan hätte, kommt nur mit --automatik und immer in eine eigene Datei."""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
import tempfile
import webbrowser
from dataclasses import replace
from datetime import timedelta
from decimal import ROUND_HALF_UP, Decimal
from html import escape
from pathlib import Path

import app_daten
import auswerten
import automatik as au
import einlesen
import kennzahlen as kz
import lesbar
import pumpenvergleich as pv
from bericht import TAGESZEITEN

ZEITEN = {name: f"{von} bis {bis} Uhr" for name, von, bis in TAGESZEITEN}

BLAETTER = ("zucker", "insulin", "vorschlag", "werte", "tage")
FUSS = "Aus einer selbst gebauten Loop-App, kein Medizinprodukt. Nur Zahlen, keine Empfehlung."
MUSTER = {"ERFUNDEN": "Muster, alle Zahlen erfunden", "Prüfbau": "Prüfbau, Sensor gespielt"}
STUFE = "Test: Loop rechnet nur mit, sie entscheidet allein. Insulin: von Hand eingetragen"
WTAG = ("Mo", "Di", "Mi", "Do", "Fr", "Sa", "So")
WTAGLANG = ("Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag", "Sonntag")
MONATE = ("Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember")
INSULIN_ZEILEN = 11                           # so viele Zeilen haben auf Blatt 2 unter den Tabellen und Bildern Platz
HOCH = 350                                   # so weit geht die Zuckerachse, höhere Werte bleiben am Rand
TINTE, GRAU, RASTER, BAND = "#14212B", "#51606B", "#D5DDE2", "#DCEEE5"

CSS = """
@page { size:210mm 297mm; margin:0; }
* { box-sizing:border-box; margin:0; } body { background:#DDE3E7; -webkit-print-color-adjust:exact; print-color-adjust:exact; }
.papier { zoom:1.1024; width:720px; height:1018px; margin:14px auto; background:#fff; color:#14212B; padding:26px 36px 18px; display:flex; flex-direction:column; overflow:hidden; font:12.5px/1.35 "Segoe UI Variable Text","Segoe UI",system-ui,sans-serif; break-after:page; }
.papier:last-child { break-after:auto; } @media print { body { background:#fff; } .papier { margin:0; } }
.papier header { display:flex; flex-wrap:wrap; justify-content:space-between; gap:0 20px; border-bottom:2px solid #14212B; padding-bottom:8px; margin-bottom:8px; } .papier header h2 { font-size:23px; line-height:1.15; letter-spacing:-.01em; } .papier header p { font-size:12px; } .papier header > div { flex:1; min-width:0; } .papier header > p { text-align:right; color:#51606B; flex:none; } .papier header > .stufe { width:100%; text-align:left; } .papier .inhalt1 { flex:1; }
.papier footer { display:flex; justify-content:space-between; gap:16px; border-top:1px solid #D5DDE2; padding-top:7px; margin-top:10px; font-size:11px; color:#51606B; } .papier h3 { font-size:14px; line-height:1.25; margin:10px 0 4px; } .papier svg { display:block; width:100%; height:auto; } .papier .legende1 { font-size:11px; color:#51606B; margin:3px 0 0; }
.papier table { width:100%; border-collapse:collapse; } .papier th, .papier td { text-align:left; padding:3px 8px 3px 0; border-top:1px solid #E3E8EB; vertical-align:top; font-weight:400; } .papier tr:first-child > * { border-top:0; } .papier th { font-size:11px; color:#51606B; } .papier td:last-child, .papier th:last-child { padding-right:0; } .papier table.zahlen { font-size:12px; } .papier[data-blatt=insulin] :is(th,td) { padding-top:.5px; padding-bottom:.5px; line-height:1.2; } .papier[data-blatt=insulin] h3 { margin:4px 0 1px; } .papier[data-blatt=insulin] header { padding-bottom:6px; margin-bottom:5px; } .papier[data-blatt=vorschlag] .zahlen :is(th,td) { padding-top:2px; padding-bottom:2px; } .papier[data-blatt=vorschlag] h3 { margin:8px 0 3px; } .papier[data-blatt=insulin] .zwei td { white-space:nowrap; } .papier .grau1 { color:#51606B; }
.papier .zwei { display:grid; grid-template-columns:1fr 1fr; gap:0 26px; } .papier .zwei:has(.stapel) { grid-template-columns:1.12fr 1fr; } .papier .bereiche1 td, .papier .zwei:has(.stapel) td { white-space:nowrap; } .papier .mal td:last-child { white-space:nowrap; text-align:right; } .papier .zwei > * { min-width:0; align-self:start; } .papier .stapel { display:grid; grid-template-columns:30px 1fr; gap:14px; } .papier .saeule { display:flex; flex-direction:column; gap:1px; border-radius:3px; overflow:hidden; } .papier .saeule i { min-height:3px; } .papier .punkt { display:inline-block; width:9px; height:9px; border-radius:2px; margin-right:6px; }
.papier .tagebilder { display:grid; grid-template-columns:repeat(7,1fr); gap:5px 8px; } .papier .tagebilder small { font-size:11px; } .papier .tagebilder svg { border:1px solid #D5DDE2; } .papier .vierer { display:grid; grid-template-columns:repeat(4,1fr); gap:12px; } .papier .vierer small { font-size:11px; color:#51606B; }
.papier .satz { font-size:12.5px; background:#EEF2F4; padding:7px 10px; border-radius:4px; } .papier .gross1 { font-size:16.5px; margin:10px 0 2px; } .papier .tag1 { border-top:1px solid #D5DDE2; padding-bottom:6px; } .papier .tag1:first-child { border-top:0; } .papier .tagzeile { display:grid; grid-template-columns:512px 1fr; gap:14px; } .papier .notiz1 { font-size:11px; margin-top:4px; overflow-wrap:anywhere; }
.papier .voll :is(td,th) { font-size:11px; padding-top:.5px; padding-bottom:.5px; } .papier .voll h3 { margin:6px 0 1px; }
.papier .kasten { border:1.5px solid #14212B; border-radius:4px; padding:8px 12px; margin:4px 0; } .papier .kasten p + p { margin-top:4px; }
"""


class KeinTag(auswerten.Abbruch):
    """Es gibt noch nichts zu zeigen."""


# --- Zahlen und Wörter --------------------------------------------------------------
def zahl(v, von=2, bis=None):
    """Mit Komma, `von` bis `bis` Stellen. Gerundet wie in der App, 0,25 also auf 0,3."""
    if v is None:
        return "–"
    bis = von if bis is None else bis
    t = f"{Decimal(repr(float(v))).quantize(Decimal(1).scaleb(-bis), ROUND_HALF_UP):f}"
    while bis > von and t.endswith("0"):
        t, bis = t[:-1], bis - 1
    return (t.lstrip("-") if float(t) == 0 else t).rstrip(".").replace(".", ",").replace("-", "−")


ie = lambda v: zahl(v, 1, 2)
komma1 = lambda v: zahl(v, 1)
mal = lambda n, eins, viele: f"{n} {eins if n == 1 else viele}"
oft = lambda n: f"{n:,} mal".replace(",", ".")
vz = lambda d: ("+" if d > 0 else "−" if d < 0 else "") + zahl(abs(d))
uhr = lambda m: f"{int(m) // 60:02d}:{int(m) % 60:02d}"
kurz = lambda t: f"{t:%d.%m.}"
tagname = lambda t: f"{WTAGLANG[t.weekday()]}, {t.day}. {MONATE[t.month - 1]}"


class Einheit:
    """Gerechnet wird in mg/dL, gezeigt in der Einheit aus der Datei."""

    def __init__(self, mmol):
        self.mmol, self.name = mmol, "mmol/L" if mmol else "mg/dL"

    def __call__(self, v):
        return "–" if v is None else zahl(v / einlesen.MGDL_JE_MMOL, 1) if self.mmol else str(kz.rund(v))

    def stufen(self):
        return ("unter 3,0", "3,0 bis 3,8", "3,9 bis 10,0", "10,1 bis 13,9", "über 13,9") if self.mmol else ("unter 54", "54 bis 69", "70 bis 180", "181 bis 250", "über 250")


def tabelle(kopf, zeilen, art=""):
    reihe = lambda z, was: "<tr>" + "".join(f"<{was}>{x}</{was}>" for x in z) + "</tr>"
    return f'<table class="{art}">' + (reihe(kopf, "th") if kopf else "") + "".join(reihe(z, "td") for z in zeilen) + "</table>"


# --- Zeichnen, immer hell und mit festen Farben -----------------------------------------
PX, LINKS, RECHTS = 648, 34, 40
pX = lambda m: LINKS + (PX - LINKS - RECHTS) * m / 1440
FETT = 'font-weight="700"'
ptext = lambda x, y, s, anker="middle", mehr="": f'<text x="{x:.1f}" y="{y:.1f}" text-anchor="{anker}" font-size="11" fill="{GRAU}" {mehr}>{s}</text>'
strecke = lambda x1, y1, x2, y2, farbe=RASTER, mehr="": f'<line x1="{x1:.1f}" x2="{x2:.1f}" y1="{y1:.1f}" y2="{y2:.1f}" stroke="{farbe}" {mehr}/>'
kasten = lambda x, y, b, h, farbe, mehr="": f'<rect x="{x:.1f}" y="{y:.1f}" width="{max(0, b):.1f}" height="{max(0, h):.1f}" fill="{farbe}" {mehr}/>'
svg = lambda b, h, inhalt, was="": f'<svg viewBox="0 0 {b} {h}" role="img" aria-label="{was}">{inhalt}</svg>'


def stundenachse(oben, unten, schriften=False):
    return "".join(strecke(pX(h * 60), oben, pX(h * 60), unten) + (ptext(pX(h * 60), unten + 14, f"{h} Uhr") if schriften else "") for h in range(0, 25, 3))


def zug(punkte, x, y, luecke):
    """Ein Pfad. Über eine Lücke wird nichts gezogen."""
    d, vor = "", None
    for m, v in punkte:
        d += ("M" if vor is None or m - vor > luecke else "L") + f"{x(m):.1f} {y(v):.1f}"
        vor = m
    return d


def flaeche(kurve, oben, unten, x, y, farbe, mehr=""):
    """Zwischen zwei Linien. Über eine Lücke wird nichts gezogen, auch nicht, wo nur die Mitte bekannt ist."""
    stuecke, vor = [], None
    for m, q in kurve:
        if q[oben] is None:
            continue
        if vor is None or m - vor > kz.VIERTEL:
            stuecke.append([])
        stuecke[-1].append((m, q)); vor = m
    return "".join(f'<path d="M{"L".join(f"{x(m):.1f} {y(q[oben]):.1f}" for m, q in s)}L{"L".join(f"{x(m):.1f} {y(q[unten]):.1f}" for m, q in reversed(s))}Z" fill="{farbe}" {mehr}/>' for s in stuecke)


def tageskurve(b, e):
    """Linien 5, 25, 50, 75, 95 Prozent. Auf Blatt 1 und 2 genau gleich groß."""
    hoch, viele, q = 216, b.viele(), [(m, w) for m, w in b.typisch() if w]
    y = lambda v: 8 + hoch - min(HOCH, v) / HOCH * hoch
    if not q:
        return svg(PX, 248, stundenachse(8, 8 + hoch, True) + ptext(PX / 2, 120, "keine Werte vom Sensor"), "Keine Werte vom Sensor")
    linie = lambda i, breit, mehr="": f'<path d="{zug([(m, w[i]) for m, w in q if w[i] is not None], pX, y, kz.VIERTEL)}" fill="none" stroke="{TINTE}" stroke-width="{breit}" stroke-linejoin="round" {mehr}/>'
    s = (flaeche(q, 4, 0, pX, y, "#E3E8EB") + flaeche(q, 3, 1, pX, y, "#B9C4CB") if viele else "") + stundenachse(8, 8 + hoch, True)
    s += "".join(strecke(LINKS, y(v), PX - RECHTS, y(v), "#2E8B62", 'stroke-width="1.5"') for v in (70, 180)) + "".join(ptext(LINKS - 5, y(v) + 4, e(v), "end", FETT if v in (70, 180) else "") for v in (0, 70, 180, 250, 350))
    gestrichelt, vor = 'stroke-dasharray="4 3"', 999
    s += (linie(0, 1, gestrichelt) + linie(4, 1, gestrichelt) + linie(1, 1) + linie(3, 1) if viele else "") + linie(2, 2.6)
    for i, name in ((0, "5 %"), (1, "25 %"), (2, "50 %"), (3, "75 %"), (4, "95 %")) if viele else ((2, "Mitte"),):
        wert = next((w[i] for _, w in reversed(q) if w[i] is not None), None)
        if wert is None:
            continue
        vor = min(vor - 11, y(wert) + 4); s += ptext(PX - RECHTS + 4, vor, name, "start", FETT if i == 2 else "")
    return svg(PX, 248, s, f"Tageskurve aus {len(b.tage)} Tagen")


# --- Zucker ---------------------------------------------------------------------------
def _zucker(b, e):
    q = kz.bereiche(b.alle_werte)
    if q is None:
        return "<p>In diesem Zeitraum gibt es keine Werte vom Sensor.</p>"
    stufen, am_tag, letzte = e.stufen(), kz.minuten_am_tag(q), b.tage[-14:]
    farben = ((4, "#B35C00", "unter 5 %"), (3, "#E0A030", "unter 25 % ¹"), (2, "#2E8B62", "über 70 %"), (1, "#D9574F", "unter 4 % ²"), (0, "#8E1B14", "unter 1 %"))
    saeule = "".join(f'<i style="flex:{q["zahl"][i] / sum(q["zahl"]) * 100:.4f};background:{f}"></i>' for i, f, _ in farben if q["zahl"][i])
    anteile = tabelle((e.name, "Anteil", "am Tag", "übliches Ziel"), [(f'<i class="punkt" style="background:{f}"></i>{stufen[i]}', f"<b>{kz.anteil(q, i)}</b>", am_tag[i], ziel) for i, f, ziel in farben], "bereiche1")
    zahlen = tabelle(("", "Wert", "übliches Ziel"), [("Sensorwerte da", f"<b>{b.sensor()} %</b>", "mindestens 70 %"), ("Mittlerer Zucker", f"<b>{e(q['mittel'])} {e.name}</b>", f"unter {e(154)} {e.name}"), ("GMI", f"<b>{komma1(q['gmi'])} %</b>", "unter 7 %"), ("Schwankung (CV)", f"<b>{komma1(q['cv'])} %</b>", "höchstens 36 %")])
    y = lambda v: 82 - min(HOCH, v) / HOCH * 80
    klein = "".join(f'<div><small>{WTAG[t.datum.weekday()]} {kurz(t.datum)}{"*" if t.lueckig else ""}</small>' + svg(90, 84, kasten(0, y(180), 90, y(70) - y(180), BAND) + f'<path d="{zug(t.zucker, lambda m: m / 1440 * 90, y, 16)}" fill="none" stroke="{TINTE}" stroke-width="1.3"/>', f"Zucker am {kurz(t.datum)}") + "</div>" for t in letzte)
    return (f'<div class="zwei"><div><h3>Zeit in den Bereichen</h3><div class="stapel"><div class="saeule">{saeule}</div>{anteile}</div></div><div><h3>Kennzahlen</h3>{zahlen}</div></div>'
            f'<h3>Tageskurve, Zucker in {e.name}</h3>{tageskurve(b, e)}<p class="legende1">Dicke Linie: Median. {"Die Flächen gibt es erst ab 5 Tagen." if not b.viele() else "Dunkle Fläche: 25 bis 75 Prozent der Tage, helle Fläche: 5 bis 95 Prozent." + " Wo die Fläche fehlt, gibt es Werte aus weniger als 5 Tagen." * any(not w or w[0] is None for _, w in b.typisch())} Grüne Linien: {e(70)} und {e(180)} {e.name}.</p>'
            f'<h3>Einzelne Tage{", die letzten 14" if len(b.tage) > 14 else ""}, je 0 bis 24 Uhr und 0 bis {e(HOCH)} {e.name}</h3><div class="tagebilder">{klein}</div><p class="legende1">Grün: {e(70)} bis {e(180)} {e.name}.{" * An diesem Tag fehlen mehr als 2 Stunden." if any(t.lueckig for t in letzte) else ""}'
            f' ¹ alles über {e(180)} zusammen, ² alles unter {e(70)} zusammen. Median: An der Hälfte der Tage lag der Zucker höher, an der anderen Hälfte tiefer. GMI: der HbA1c, geschätzt aus dem mittleren Zucker. Alle Zahlen sind gerundet: Steht genau die Zielzahl da, kann das Ziel knapp erreicht sein. Übliche Ziele, gedacht für 14 Tage: internationaler Konsens 2019, mittlerer Zucker und GMI: International Diabetes Center 2024.</p>')


# --- Insulin und Essen --------------------------------------------------------------------
def _geaendert(b, *ohne) -> str:
    """„Basalrate am 02.02., Kohlenhydratfaktor 3 mal, zuletzt am 05.02.“, endet immer mit einem Datum und seinem Punkt."""
    je = {}
    for a in b.aenderungen():
        if a["name"] not in ohne:
            je.setdefault(NAMEN.get(a["name"], a["name"]), []).append(kurz(a["ab"]))
    return ", ".join(f"{n} am {' und '.join(dict.fromkeys(l))}" if len(set(l)) < 3 else f"{n} {len(l)} mal, zuletzt am {l[-1]}" for n, l in je.items())


def _nicht_lesbar(b, umstaende) -> str:
    """Für „Insulin und Essen“: Was in der Datei kaputt ist, fehlt in jeder Zahl hier. Sonst sähe es vollständig aus."""
    weg = [f for f in b.unlesbar if f.art in lesbar.MEHRZAHL and (umstaende or f.art != "Umstand")]
    basal = [f"Basalrate ab {kurz(f.ort)}" if f.ort else "eine Basalrate" for f in b.unlesbar if f.art == "Basalrate" and f.weg] + [f"eine Änderung an den Werten ab {kurz(f.ort)}" if f.ort else "eine Änderung an den Werten" for f in b.unlesbar if f.art == lesbar.IRGENDEINER]
    return f"<b>In der Datei nicht lesbar, fehlt hier:</b> {', '.join(([lesbar.aufzaehlung(weg)] if weg else []) + basal)}. " if weg or basal else ""


def _widerspruch(b):
    """Was sich in ihren Einträgen widerspricht und hier eine Zahl falsch macht. Wer recht hat, weiß das Programm nicht, also steht es als „oder“ da."""
    ids = {x.id for x in b.eintraege}
    def tage(l):
        t = list(dict.fromkeys(kurz(x.ort) for x in sorted((x for x, _ in l if x.id in ids), key=lambda x: x.bolus.zeit)))
        return ", ".join(t[:4]) + " und öfter" * (len(t) > 4)
    pause, weg = tage(app_daten._dosen_in_pause(b.d)), tage(app_daten._offene_abbrueche(b.d))
    return (f"<b>Boli aus der Pumpe mitten in einer eingetragenen Pause am {pause}:</b> Die Pause oder die Boli stimmen nicht. " if pause else "") + (f"<b>Verzögerter Bolus am {weg}, vielleicht abgebrochen:</b> Dann kam weniger Insulin an, als hier steht. " if weg else "")


def _laut_pumpe(b, v):
    """Was der Pumpenexport anders sagt: (Satz für „Insulin und Essen“, {Tag: Zusatz für „Tag für Tag“}, Satz für „Eingestellte Werte“). Je Blatt nur, was dort eine Zahl falsch macht, und immer mit den Tagen, für die er gilt. Eingerechnet wird nichts."""
    if v is None or v.von is None:
        return "", {}, ""
    tage, je_tag = [t.datum for t in b.tage], {}
    von, bis = max(v.von.date(), tage[0]), min((v.bis - timedelta(minutes=1)).date(), tage[-1])      # endet er um Mitternacht, gehört der neue Tag nicht dazu
    drin = lambda *namen: [p for n in namen for p in getattr(v, n) if von <= p.ort.date() <= bis]
    def am(p, wort, menge=0.0):                                                # `welt` ist bei „andere Uhrzeit“ die frühere der zwei Zeiten
        t = b.uhr.ort(p.welt).date() if p.welt else p.ort.date()
        je_tag.setdefault(t, {}).setdefault(wort, []).append(menge)
    teile, fehlt = [], drin("fehlt_app")
    if fehlt:
        teile.append(f"{mal(len(fehlt), 'Bolus fehlt', 'Boli fehlen')} hier, zusammen {ie(kz.je2(sum(p.pumpe for p in fehlt)))} IE")
    for namen, eins, viele, wort in ((("fehlt_app",), "", "", "Bolus"), (("fehlt_pumpe",), "Bolus steht nur hier", "Boli stehen nur hier", "Bolus nicht da"), (("unklar",), "Bolus lässt sich nicht zuordnen", "Boli lassen sich nicht zuordnen", "Bolus nicht zuzuordnen"), (("menge",), "Bolus hatte eine andere Menge", "Boli hatten eine andere Menge", "andere Menge"),
                                     (("zeit",), "Bolus kam zu einer anderen Uhrzeit", "Boli kamen zu einer anderen Uhrzeit", "andere Uhrzeit"), (("verzoegert",), "Bolus kam zum Teil verzögert", "Boli kamen zum Teil verzögert", "zum Teil verzögert"), (("als_pen",), "Dosis vom Pen kam aus der Pumpe", "Dosen vom Pen kamen aus der Pumpe", "Pumpe statt Pen"),
                                     (("essen",), "Mahlzeit hatte andere Gramm", "Mahlzeiten hatten andere Gramm", "andere Gramm"), (("basal_fehlt_app", "basal_fehlt_pumpe", "basal_anders", "basal_rate"), "Pause oder Rate war anders", "Pausen oder Raten waren anders", "andere Pause oder Rate")):
        l = drin(*namen)
        if l and eins:
            teile.append(mal(v.wie_viele_unklar(l) if namen == ("unklar",) else len(l), eins, viele) + (f", höchstens {max(abs(p.minuten) for p in l)} Minuten daneben" + ", oder die Uhr der Pumpe ging anders" * any(abs(m) >= pv.SPRUNG for _, m in v.uhren) if wort == "andere Uhrzeit" else ""))
        for p in l:
            am(p, wort, p.pumpe or 0.0)
    unklar = any(f.weg and f.art in ("Basalrate", lesbar.IRGENDEINER) for f in b.d.unlesbar)      # sonst stünde daneben ein alter Plan aus der App
    plaene = [] if unklar else [p for p in v.basalplan if p.von.date() <= bis and p.bis.date() >= von]
    if plaene:
        teile.append("es lief ein anderer Basalplan")
        for t in tage:
            if any(max(p.von.date(), von) <= t <= min(p.bis.date(), bis) for p in plaene):
                je_tag.setdefault(t, {})["anderer Basalplan"] = []
    werte = [s.split(". Loops")[0] + ("" if len(plaene) < 3 and all(len(p.stunden) < 5 for p in plaene) else " und weitere Zeiten") + "." for s in replace(v, basalplan=[replace(p, stunden=p.stunden[:4]) for p in plaene[:2]])._plan_satz()]
    for i, (ab, m) in enumerate(v.uhren):                                      # jeder Abschnitt, der in den Zeitraum reicht, nicht nur der letzte
        a, z = max(ab.date(), von) if i else von, min(v.uhren[i + 1][0].date(), bis) if i + 1 < len(v.uhren) else bis
        if abs(m) < pv.SPRUNG or a > z:
            continue
        stuecke = []
        for t in (t for t in b.tage if a <= t.datum <= z):                     # je Tag gegen das iPhone: `m` ist nur der Abstand zu dem, was in der App steht, und die Uhr am iPhone kann mitten im Abschnitt springen
            if stuecke and t.datum == z and i + 1 < len(v.uhren):              # am letzten Tag steht in der App oft schon der neue Stand
                stuecke[-1][1] = z
                continue
            um = t.bis - timedelta(seconds=1) if t.datum == a else t.von + timedelta(hours=12)
            echt = kz.rund((b.r.stand(um)["Uhr"] - (b.uhr.ort(um) - um).total_seconds()) / 60 + m)
            if stuecke and stuecke[-1][2] == echt:
                stuecke[-1][1] = t.datum
            else:
                stuecke.append([t.datum, t.datum, echt])
        for x, y, echt in stuecke:
            wie = "wie das iPhone, anders als in der App steht" if abs(echt) < pv.VERSATZ_AB else f"rund {abs(echt)} Minuten {'vor' if echt > 0 else 'nach'}, verglichen mit dem iPhone"
            werte.append(f"{'Am ' + kurz(x) if x == y else f'Vom {kurz(x)} bis {kurz(y)}'} ging die Uhr der Pumpe {wie}, oder die Boli stehen hier mit einer anderen Uhrzeit.")
        for t in tage if v.spricht_fuer_uhr(i) else ():                        # da stehen die Boli nicht einzeln als „andere Uhrzeit“ da
            if a <= t <= z:
                je_tag.setdefault(t, {}).setdefault("andere Uhrzeit", [])
    laut = f"Laut Pumpenexport vom {kurz(von)} bis {kurz(bis)}: "
    zusatz = lambda w: "laut Pumpe " + ", ".join(f"{mal(len(l), 'Bolus', 'Boli')} mehr ({ie(kz.je2(sum(l)))} IE)" if wort == "Bolus" else f"{len(l)} mal {wort}" if len(l) > 1 else wort for wort, l in w.items())
    return (f"<b>{laut}</b>" + ", ".join(teile) + "." if teile else ""), {t: ", " + zusatz(w) for t, w in je_tag.items()}, (laut + " ".join(werte) if werte else "")


def _insulin(b, e, umstaende, laut="") -> list:
    """Eine Seite. Steht zu viel dazu, kommt „rund ums Essen“ auf eine zweite."""
    s, besondere = b.schnitt(), [kurz(t.datum) for t in b.tage if t.datum.isoformat() in b.d.besonders]
    boli, essen = [x for x in b.eintraege if x.bolus.einheiten], [x for x in b.eintraege if x.bolus.gramm]
    hoechst = max([8] + [x.bolus.einheiten for x in boli])
    streifen = lambda name, inhalt: svg(PX, 38, f'{stundenachse(0, 38)}{strecke(LINKS, 37, PX - RECHTS, 37, GRAU)}{inhalt}<text x="{LINKS + 3}" y="11" font-size="11" font-weight="700" fill="{TINTE}" paint-order="stroke" stroke="#fff" stroke-width="4">{name}</text>', name)
    hoehe = lambda wert: max(2, wert / hoechst * 29)
    def strich(m, wert, offen):
        h = hoehe(wert)
        return kasten(pX(m) - 2, 37 - h, 4, h, "#fff" if offen else "#1C5DBD", 'stroke="#1C5DBD" stroke-width="1" opacity=".75"')
    minute = lambda t: kz._minuten(b.uhr.ort(t))
    pen, belegt = "", []
    for v in sorted((v for v in boli if not v.pumpe), key=lambda v: kz._minuten(v.ort)):      # ein „P“ über jedem Pen-Strich. Stehen zwei zu nah, rückt es nach oben, und wo kein Platz mehr ist, höchstens `RUECKT` zur Seite. Reicht auch das nicht, fällt es weg: Es stünde bei einer Uhrzeit ohne Dosis
        x, y = soll, _ = pX(kz._minuten(v.ort)), max(9, 34 - hoehe(v.bolus.einheiten))
        while any(abs(a - x) < 9 and abs(c - y) < 10 for a, c in belegt):
            x, y = (x, max(9, y - 1)) if y > 9 else (x + 1, y)
        if x - soll <= RUECKT:
            pen += ptext(x, y, "P"); belegt.append((x, y))
    reihen = streifen("Essen in Gramm", "".join(f'<circle cx="{pX(kz._minuten(b.gegessen_ort(x))):.1f}" cy="26" r="{x.bolus.gramm ** .5 * 1.05:.1f}" {'fill="#fff" stroke="#B97C00"' if x.gegen else 'fill="#B97C00" opacity=".45"'}/>' for x in essen))
    reihen += streifen("Ihre Boli in IE", "".join(strich(kz._minuten(x.ort), x.bolus.einheiten, not x.bolus.gramm or not x.pumpe) for x in boli) + pen)
    x0, y = lambda o: 24 + (o + 60) / 300 * 126, lambda v: 80 - min(HOCH, v) / HOCH * 76
    bilder = ""
    rund_ums = b.rund_ums_essen()
    mit = sum(map(b.mit_insulin, essen))
    ohne, stumm = s["essen"] - mit, sum(v["ohne"] for v in rund_ums.values())
    dazu = ", ".join(f"{name} {v['dazu']} von {v['zahl']}" + f" ({v['gegen']} gegen Unterzucker)" * bool(v["gegen"]) for name, v in rund_ums.items() if v["kurve"] and v["dazu"]); nachts = mit - sum(v["zahl"] for v in rund_ums.values()) - stumm      # der Satz gilt für die Kurven, die da sind
    for name, v in rund_ums.items():
        k = [(m, q) for m, q in v["kurve"] if q]
        bild = kasten(24, y(180), 126, y(70) - y(180), BAND) + (flaeche(k, 3, 1, x0, y, "#B9C4CB", 'opacity=".8"') + f'<path d="{zug([(m, q[2]) for m, q in k], x0, y, kz.VIERTEL)}" fill="none" stroke="{TINTE}" stroke-width="2"/>' if k else ptext(101, 40, "danach meist noch") + ptext(101, 54, "eine Mahlzeit") if v["folgt"] and v["zahl"] >= kz.AB_TAGEN else ptext(87, 44, "zu wenige"))
        bild += strecke(x0(0), 4, x0(0), 80, TINTE, 'stroke-dasharray="2 2"') + "".join(ptext(21, y(w) + 4, e(w), "end") for w in (70, 180)) + ptext(x0(0), 93, "Essen") + ptext(133, 93, "+4 Std.")
        bilder += f'<div><b>{name}</b> <small>{ZEITEN[name]}</small>{svg(154, 96, bild, f"Zucker rund ums Essen, {name}")}<small>{f"{mal(v["zahl"], "Mahlzeit", "Mahlzeiten")}, Ø {v["gramm"]} g" if v["zahl"] else "keine Sensorwerte danach" if v["ohne"] else "kein Essen mit Insulin"}</small></div>'
    je = lambda k: komma1(k / s["tage_mit"])
    dauer = lambda p, keine: f"{p[0]}, zusammen {komma1(p[1])} Std." if p[0] else keine
    neu = _geaendert(b, "Uhr", "Sicherheitsgrenze", "Maximaler Bolus", "Maximale Basalrate", "Korrekturbereich")      # die vier gelten nur für Loops Vorschlag
    ohne_ende = {u.art for u in b.umstaende if u.offen}
    arten = ", ".join(f"{app_daten.UMSTAENDE[a]} {k}" + (" (ohne Ende)" if a in ohne_ende else "") for a, k in s["umstaende"].most_common()) or "keine"
    oben = (f'<h3>Dieselbe Tageskurve wie auf Seite 1, darunter Essen und Insulin zur selben Uhrzeit</h3>{tageskurve(b, e)}{reihen}<p class="legende1">Offen: Essen gegen Unterzucker, Korrektur (auch zu einer Mahlzeit), Pen (P). Gefüllt: Mahlzeit.</p>')
    tabellen = ('<div class="zwei"><div>'
            + "<h3>Insulin</h3>" + tabelle(("", "je Tag im Schnitt", "Anteil"), [("Gesamt", f"<b>{komma1(s['gesamt'])} IE</b>", "100 %"), ("davon Basal, gerechnet ¹", f"<b>{komma1(s['basal'])} IE</b>", f"{100 - s['bolus_prozent']} %"), ("davon Bolus", f"<b>{komma1(s['bolus'])} IE</b>", f"{s['bolus_prozent']} %")])
            + "<h3>Boli</h3>" + tabelle(("", "je Tag im Schnitt", "zusammen"), [(name, komma1(s["je_tag"][k]), f"<b>{s[k]}</b>") for name, k in (("Alle", "boli"), ("davon Mahlzeit", "mahlzeit"), ("davon Korrektur", "korrektur"), *([("davon mit Pen", "pen")] if s["pen"] else []))])
            + "</div><div><h3>Essen</h3>" + tabelle(("", "je Tag im Schnitt", "zusammen"), [("Kohlenhydrate", f"<b>{s['gramm']} g</b>", ""), ("Einträge mit Essen", je(s["essen"]), s["essen"]), ("davon gegen Unterzucker", je(s["gegen"]) + (f" mal, {s['gegen_gramm']} g" if s["gegen"] else ""), s["gegen"])])
            + "<h3>Im ganzen Zeitraum</h3>" + tabelle(None, [("Tage ohne Bolus", f"{s['ohne_bolus']}, davon ganz ohne Eintrag {s['ohne_eintrag']}{' ²' if s['ohne_eintrag'] else ''}" if s["ohne_bolus"] else "0"), *([("Boli, zum Teil verzögert", s["verzoegert"])] if s["verzoegert"] else []), ("Pod-Wechsel", s["pod"] or "keiner eingetragen"), ("Pausen", dauer(s["pausen"], "keine")), ("Rate von Hand geändert", dauer(s["geaendert"], "nie"))])
            + "</div></div>")
    unten = f'<h3>Zucker rund ums Essen in {e.name}, von 1 Stunde davor bis 4 Stunden danach</h3><div class="vierer">{bilder}</div>'
    nicht = [t for n, t in ((ohne, f"{mal(ohne, 'Eintrag', 'Einträge')} ohne Insulin, davon {s['gegen']} gegen Unterzucker"), (stumm, f"{mal(stumm, 'Mahlzeit', 'Mahlzeiten')} ohne Sensorwerte danach")) if n]
    zum_essen = "<b>Zucker rund ums Essen:</b> Nur Mahlzeiten mit Insulin. " if s["essen"] else ""
    zum_essen += f"In den 4 Stunden danach kam noch Essen oder Insulin dazu: {dazu}. Das Ende der Kurve sagt dann wenig. " if dazu else ""      # je Tageszeit: Kam es abends 13 von 14 mal vor, sagt genau dieses Bild nichts über den Faktor
    zum_essen += (f"Nicht dabei: {', '.join(nicht)}. " if nicht else "") + (f"Essen in der Nacht, 22 bis 5 Uhr, ist hier nicht dabei: {mal(nachts, 'Eintrag', 'Einträge')}. " if nachts else "")
    wort = lambda m: f"{abs(m)} Minuten {'nach' if m > 0 else 'vor'} dem Essen"
    je = {n: v["abstand"] for n, v in rund_ums.items() if v["zahl"] >= kz.AB_TAGEN}
    fern = {n: m for n, m in je.items() if abs(m) > kz.ABSTAND.total_seconds() / 60}      # je Tageszeit wie die Bilder: Spritzt sie nur morgens spät, ist die Mitte aller Mahlzeiten 0
    if len(fern) == len(je) > 1 and len({m > 0 for m in fern.values()}) == 1:      # ein Satz für alle nur, wenn alle auf derselben Seite liegen. Sonst sagt er für eine Tageszeit das Gegenteil
        zum_essen += f"Das Insulin kam (Median) {wort(b.abstand([x for n in je for x in rund_ums[n]["essen"]]))}. "
    elif fern:
        zum_essen += "Das Insulin kam (Median) " + ", ".join(f"am {n} {wort(m)}" for n, m in fern.items()) + ". "
    basal = "¹ aus Basalplan, Pausen und geänderten Raten. " + ("² zählen im Schnitt nicht mit. " if s["ohne_eintrag"] else "")
    basal += "An jedem Tag gab die Pumpe laut ihren Einträgen mindestens 6 Stunden kein Basalinsulin ab, der Schnitt zählt sie trotzdem. " if s["alle_fremd"] else f"{mal(s['fremd'], 'Tag', 'Tage')} beim Insulin und bei den Boli nicht im Schnitt, da gab die Pumpe laut ihren Einträgen mindestens 6 Stunden kein Basalinsulin ab. " if s["fremd"] else ""
    allgemein = ((f'Im Zeitraum geändert: {neu} Davor und danach sind hier gemischt. ' if neu else '') + (f'Dabei {mal(len(besondere), "besonderer Tag", "besondere Tage")} ({", ".join(besondere[:4])}{" und mehr" if len(besondere) > 4 else ""}). ' if besondere else '')
            + ('' if umstaende else 'Umstände wie Krankheit sind in diesem Bericht nicht enthalten.'))
    fuss = lambda t: f'<p class="legende1">{t.strip()}</p>' if t.strip() else ""
    hand, tage_ = b.von_hand(), len(b.tage)
    if hand:
        anzahl = lambda zahl: " und ".join(f"{n} mal {w}" + f" (davon {null} mal auf 0)" * bool(null) for w, (n, null) in zahl.items())
        spanne = lambda x, y: "den ganzen Tag" if (x, y) == (0, 24) else f"den ganzen Tag außer {y % 24} bis {x or 24} Uhr" if len(stuecke) == 1 and (x - y) % 24 in (1, 2) else f"von {x} bis {y} Uhr"
        saetze, genannt = [], [was for _, stuecke, was in hand if stuecke]
        for zahl, stuecke, _ in hand:
            if len({q[2:] for q in stuecke}) == 1 and stuecke[0][2] == stuecke[0][3] and len(stuecke) > 1:      # überall gleich viele Tage: eine Zahl für alle Uhrzeiten
                wann = [f"von {' und '.join(f'{x} bis {y}' for x, y, *_ in stuecke)} Uhr an {stuecke[0][2]} von {tage_} Tagen"]
            else:
                wann = [f"{spanne(x, y)} an {a}{f' bis {z}' * (z > a)} von {tage_} Tagen" for x, y, a, z in stuecke]
            saetze.append(", ".join([anzahl(zahl), *wann]))
        folge = "" if not genannt else "Die Kurve zeigt diese Stunden mit der geänderten Rate, nicht mit dem Plan. " if set(genannt) == {"nie"} else "Nur an diesen Tagen zeigt die Kurve die geänderte Rate" + ", an den anderen den Plan" * ("manchmal" not in genannt) + ". "
        hand = f"<b>Rate von Hand{' und Pausen' * any('pausiert' in zahl for zahl, *_ in hand)}:</b> {', '.join(saetze)}. {folge}"
    else:
        hand = ""
    davor = _widerspruch(b) + _nicht_lesbar(b, umstaende) + f"{laut} " * bool(laut) + f"<b>Umstände, von ihr eingetragen:</b> {arten}. " * bool(umstaende) + hand
    alles = davor + zum_essen + basal + allgemein                              # ein Absatz, sonst beginnt jede Angabe eine neue Zeile
    if len(umbruch(alles.replace("<b>", "").replace("</b>", ""), UNTEN_BREIT)) <= INSULIN_ZEILEN:
        return [oben + tabellen + unten + fuss(alles)]
    return [oben + fuss(allgemein), tabellen + unten + fuss(alles)]            # zuerst der Tag im Bild, dann die Zahlen und das Essen


# --- Loops Vorschlag und ihre Dosis ------------------------------------------------------------
def _vorschlag(b, e, v, mindest, kurven) -> str:
    """Immer eine Seite. Bewertungen, Gründe und was danach passierte stehen nur in bericht.html: Auf dem Papier liest sie jemand, der nicht nachfragen kann. `kurven`: die Seiten mit den Kurven."""
    k = v["zeile"]
    zeilen = [(q["zeit"], q["zahl"], *(('<span class="grau1">zu wenige</span>', "", "", "") if q["zu_wenige"] else (q["weniger"], q["gleich"], q["mehr"], vz(q["unterschied"]) + " IE"))) for q in v["tabelle"]]
    weit = max(2, -int(-max((abs(d) for _, d, _ in v["punkte"]), default=0) // 1))      # mindestens 2 IE, sonst bis zum größten Unterschied
    y = lambda d: 74 - d / weit * 62
    bild = stundenachse(8, 140, True) + "".join(strecke(LINKS, y(d), PX - RECHTS, y(d), RASTER if d else TINTE) + ptext(LINKS - 5, y(d) + 4, ("+" if d > 0 else "−" if d < 0 else "") + ie(abs(d)).removesuffix(",0"), "end") for d in (weit, weit / 2, 0, -weit / 2, -weit))
    bild += "".join(f'<circle cx="{pX(m):.1f}" cy="{y(d):.1f}" r="3.6" fill="{TINTE if mahlzeit else "#fff"}" stroke="{TINTE}" opacity=".6"/>' for m, d, mahlzeit in v["punkte"])
    groesste = [(kurz(g["zeit"]), f'{g["zeit"]:%H:%M}', f'{kz.rund(g["gramm"])} g' if g["gramm"] else "–", e(g["zucker"]), "–" if g["aktiv"] is None else ie(g["aktiv"]) + " IE", f'<b>{ie(g["loop"])} IE</b>', f'<b>{ie(g["eigene"])} IE</b>') for g in v["groesste"]]
    besondere = f' Dazu {"kommt" if k["besondere"] == 1 else "kommen"} {mal(k["besondere"], "Bolus", "Boli")} an {mal(v["besondere_tage"], "besonderen Tag", "besonderen Tagen")}, {"er zählt" if k["besondere"] == 1 else "sie zählen"} hier nicht mit.' if k["besondere"] else ""
    neu = _geaendert(b, "Uhr", "Maximale Basalrate")
    neu = f" Im Zeitraum geändert, jeder Vorschlag ist mit dem Wert von damals gerechnet: {neu}" if neu else ""
    n, korr = k["nicht"], sum(not mahlzeit for *_, mahlzeit in v["punkte"])
    nicht = ", ".join(s for s, da in ((f"{n['grenze']} mal hielt Loop sich wegen der Sicherheitsgrenze zurück", n["grenze"]), (f"{n['hand']} mal wirkte noch eine Pause oder eine Rate von Hand", n["hand"]), (f"{n['offen']} mal stand davor oder bald danach Essen ohne Insulin", n["offen"]), (f"{n['langsam']} mal langsames Essen", n["langsam"]),
                                      (f"{n['abstand']} mal lagen Bolus und Essen über {int(kz.ABSTAND.total_seconds() // 60)} Minuten auseinander", n["abstand"]),
                                      (f"{n['teile']} mal kam in den {int(kz.TEILE.total_seconds() // 60)} Minuten danach noch Insulin dazu", n["teile"]), (f"{n['ohne']} ohne Vergleich", n["ohne"])) if da)
    unten = ["Insulin aktiv unter 0: Davor floss weniger Basalinsulin als im Plan."] if any((g["aktiv"] or 0) < 0 for g in v["groesste"]) else []
    unten += [f'Bei {mal(v["begrenzt"], "verglichenen Bolus", "verglichenen Boli")} stand Loops Vorschlag am maximalen Bolus.'] if v["begrenzt"] else []
    return (f'<p class="satz">Sie hat zuerst dosiert und Loops Vorschlag erst danach gesehen. Loop rechnet mit ihrer Basalrate und ihren Faktoren, aber mit eigenem Korrekturbereich und immer mit 6 Stunden Wirkdauer. Ob ihre Werte stimmen und wer richtig lag, sagt der Vergleich nicht, auch nicht, wenn fast alles gleich ist. Das zeigen eher die Kurven auf Seite {" und ".join(map(str, kurven))}.{besondere}{neu}</p><p class="gross1"><b>{k["verglichen"]}</b> von {mal(k["alle"], "Bolus", "Boli")} verglichen: <b>{k["gleich"]}</b> etwa gleich, <b>{k["weniger"]}</b> weniger als Loop, <b>{k["mehr"]}</b> mehr als Loop.</p>'
            + (f'<p class="legende1">Nicht dabei: {nicht}.</p>' if nicht else "") +
            f'<h3>Mahlzeiten nach Tageszeit{f", ohne {mal(korr, 'Korrektur', 'Korrekturen')}" if korr else ""}</h3>{tabelle(("", "Anzahl", "weniger als Loop", "etwa gleich", "mehr als Loop", "Unterschied, Median"), zeilen, "zahlen")}<p class="legende1">Unterschied: Loops Vorschlag minus ihre Dosis. „Etwa gleich“ heißt höchstens 0,3 IE oder 10 % ihrer Dosis auseinander, diese Grenze legt das Diabetesteam fest.'
            f' Unter {mindest} Mahlzeiten steht „zu wenige“, auch die Mindestzahl legt das Diabetesteam fest. Morgen 5 bis 10 Uhr, Mittag bis 15, Nachmittag bis 17, Abend bis 22, sonst Nacht.</p>'
            f'<h3>Loops Vorschlag minus ihre Dosis, über den Tag</h3>{svg(PX, 158, bild, "Unterschied je Bolus nach Uhrzeit")}<p class="legende1">Senkrecht IE. Über der Linie: Loop hätte mehr gegeben. Gefüllt: Mahlzeit, offen: Korrektur.</p>'
            f'<h3>Die {"fünf " if len(groesste) == 5 else ""}größten Unterschiede der verglichenen Boli</h3>{tabelle(("Tag", "Uhr", "Essen", "Zucker davor", "Insulin aktiv", "Loop", "Dosis"), groesste, "zahlen") if groesste else "<p>Es gab keine.</p>"}'
            + (f'<p class="legende1">{" ".join(unten)}</p>' if unten else ""))


# --- Eingestellte Werte --------------------------------------------------------------------------
NAMEN = {"Kohlenhydrate zu Insulin": "Kohlenhydratfaktor", "Uhr": "Uhr an der Pumpe"}
ZUCKER = ("Korrekturfaktor", "Korrekturbereich", "Sicherheitsgrenze")


def _einheit(name, e):
    return {"Basalrate": "IE je Stunde", "Kohlenhydrate zu Insulin": "Gramm je IE", "Korrekturfaktor": f"{e.name} je IE", "Maximaler Bolus": "IE", "Maximale Basalrate": "IE je Stunde"}.get(name, e.name)


def _stufe(name, z, e):
    return f"{e(z[1])} bis {e(z[2])}" if len(z) == 3 else e(z[1]) if name in ZUCKER else zahl(z[1], 0, 1) if name.startswith("Kohlen") else ie(z[1])


def _wert(name, w, e):
    """Ein eingestellter Wert in einer Zeile."""
    if name == "Insulin":
        return escape(str(w))
    if name == "Uhr":
        return f"{'+' if w >= 0 else '−'}{abs(w) / 60:.0f} Minuten zur Weltzeit"
    if name in app_daten.EINZELN:
        return f"{_stufe(name, w[0], e)} {_einheit(name, e)}"
    return ", ".join(f"{uhr(z[0])}\u00a0{_stufe(name, z, e)}" for z in w)      # Uhrzeit und Wert bleiben in einer Zeile


def _werte(b, e, laut=""):
    """Eine Seite, bei vielen Änderungen mehrere."""
    w, fehlt = b.werte(), b.unbekannt(b.tage[-1].bis - timedelta(seconds=1))      # was nicht sicher ist, bleibt leer. Der Wert davor stünde da wie der richtige
    offen = [f"{f.ort:%d.%m. %H:%M}" if f.ort else "ohne lesbare Zeit" for f in b.unlesbar if f.art == lesbar.IRGENDEINER]
    laut = " ".join(([f"Eine Änderung ist in der Datei nicht lesbar ({', '.join(offen)}), auch nicht, welcher Wert es war."] if offen else []) + ([laut] if laut else []))
    zeig = lambda name, wert: "nicht lesbar" if wert is None else _wert(name, wert, e)
    def plan(name):
        if name in fehlt:
            return f"<h3>{NAMEN.get(name, name)}</h3><p>In der Datei nicht lesbar{f', gilt ab {fehlt[name]:%d.%m. %H:%M}' if fehlt[name] else ''}.</p>"
        zeilen = [(uhr(z[0]), _stufe(name, z, e)) for z in w[name]]
        if name == "Basalrate":
            enden = [z[0] for z in w[name][1:]] + [1440]
            zeilen.append(("<b>Summe am Tag</b>", f"<b>{ie(kz.je2(sum(z[1] * (bis - z[0]) / 60 for z, bis in zip(w[name], enden))))} IE</b>"))
        return f"<h3>{NAMEN.get(name, name)}</h3>{tabelle(('ab', _einheit(name, e)), zeilen)}"
    ende = b.tage[-1].bis - timedelta(seconds=1)                           # beide Uhren am Ende des Zeitraums, nicht heute
    abstand = (w["Uhr"] - (b.uhr.ort(ende) - ende).total_seconds()) / 60
    neben = lambda u: kz.rund((b.r.stand(u)["Uhr"] - (b.uhr.ort(u) - u).total_seconds()) / 60)
    tage = [(t.datum, max(l, key=abs) if sum(abs(m) >= pv.SPRUNG for m in l) >= 6 else 0) for t in b.tage for l in [[neben(t.von + timedelta(hours=h, minutes=30)) for h in range(int(t.stunden))]]]      # ein Tag zählt, wenn es an ihm mindestens 6 Stunden so war
    anders = [(t, m) for t, m in tage if abs(m) >= pv.SPRUNG]
    if anders and "Uhr" not in fehlt and any(abs(m - abstand) >= pv.SPRUNG for _, m in tage):      # eine Reise mitten im Zeitraum: Am Ende passt wieder alles, und eine Änderung an der Pumpe gab es nicht
        am, von = [f"{t:%d.%m.}" for t, _ in anders], [abs(m) for _, m in anders]
        satz = f"Laut App: {f'Am {am[0]}' if len(am) == 1 else f'An {len(am)} Tagen zwischen {am[0]} und {am[-1]}'} ging die Uhr der Pumpe {'bis zu ' if min(von) < max(von) else ''}{max(von)} Minuten anders als das iPhone. Um so viel liefen die Pläne da neben den Kurven."
        laut = satz + f" {laut}" * bool(laut)
    spitze = {"normal": 75, "fiasp": 55}[app_daten.INSULIN[w["Insulin"]]]
    links, rechts = [plan(n) for n in ("Basalrate", "Kohlenhydrate zu Insulin")], [plan(n) for n in ("Korrekturfaktor", "Korrekturbereich")]
    rechts += ["<h3>Grenzen</h3>" + tabelle(None, [(n, "nicht lesbar" if n in fehlt else _wert(n, w[n], e)) for n in ("Sicherheitsgrenze", "Maximaler Bolus", "Maximale Basalrate")]),
               "<h3>Insulin</h3>" + tabelle(None, [("Sorte", "nicht lesbar" if "Insulin" in fehlt else escape(w["Insulin"])), ("Wirkdauer in Loop", "fest 6 Stunden, dazu 10 Minuten Anlauf"), ("Stärkste Wirkung in Loop", "nicht lesbar" if "Insulin" in fehlt else f"fest nach {spitze + 10} Minuten, Anlauf mitgerechnet"),
                                                   ("Uhr an der Pumpe", "nicht lesbar" if "Uhr" in fehlt else "wie am iPhone" if abs(abstand) < 1 else f"{abs(abstand):.0f} Minuten {'vor' if abstand > 0 else 'nach'}, verglichen mit dem iPhone")])]
    lang = max(len(w["Basalrate"]) + len(w["Kohlenhydrate zu Insulin"]), len(w["Korrekturfaktor"]) + len(w["Korrekturbereich"]) + 9)
    voll = lang > 20                                                       # Pläne mit bis zu 24 Stufen gehen nur klein auf eine Seite
    stand, hinweis, ueber = '<p class="legende1">Stand am Ende des Zeitraums. Uhrzeiten hier nach der Uhr der Pumpe, Kurven und Einträge nach dem iPhone.</p>', f'<p class="legende1"><b>{laut}</b></p>' if laut else "", "<h3>Jede Änderung im Zeitraum</h3>"
    zuerst, kopf = [], f'{stand}<div class="zwei{" voll" if voll else ""}"><div>{"".join(links)}</div><div>{"".join(rechts)}</div></div>{hinweis}{ueber}'
    if lang > 36:                                                          # zu viel für eine Seite: zuerst Basalrate und Kohlenhydratfaktor, dann der Rest
        zwei = lambda l: '<div class="zwei voll">' + "".join(f"<div>{x}</div>" for x in l) + "</div>"
        zuerst, kopf, laut, lang = [stand + zwei(links) + hinweis], stand + zwei(rechts) + ueber, "", max(len(w["Korrekturfaktor"]), len(w["Korrekturbereich"])) + 9
    aend = [(f'{a["ab"]:%d.%m. %H:%M}', NAMEN.get(a["name"], a["name"]), zeig(a["name"], a["alt"]), zeig(a["name"], a["neu"])) for a in b.aenderungen()]
    if not aend:
        return [*zuerst, kopf + "<p>Keine.</p>"]
    hoch = lambda z: 9 + 17 * (1 + max(len(z[1]) // 9 + 1, len(z[2]) // 40, len(z[3]) // 40))      # Pixel, lange Pläne brauchen mehrere Zeilen
    seiten, frei = [[]], 730 - (18 if voll else 27) * (lang + 3) - 15 * -(-len(laut) // 100)
    for z in aend:
        if frei < hoch(z):
            seiten.append([]); frei = 760
        seiten[-1].append(z); frei -= hoch(z)
    return zuerst + [(kopf if i == 0 else "<h3>Jede Änderung im Zeitraum, Fortsetzung</h3>") + (tabelle(("Gilt ab", "Wert", "alt", "neu"), z) if z else "<p>Steht auf der nächsten Seite.</p>") for i, z in enumerate(seiten)]


# --- Tag für Tag -------------------------------------------------------------------------------------
ZEICHEN = {"gleich": "=", "mehr": "▲", "weniger": "▼"}
BLATT_T = 512


def _reihe(y, liste, x, daneben=False):
    """Beschriftungen nebeneinander, ohne dass sie sich überdecken: erst von links nach rechts, dann vom rechten Rand zurück. Werden es zu viele für eine Zeile, wird die Schrift kleiner.
    `daneben`: rechts von der Stelle statt mittig darauf."""
    breit = [len(text) * 5.7 + 5 for _, text in liste]
    klein = min(1, (x(1440) - 30) / sum(breit)) if liste else 1
    breit = [b * klein for b in breit]
    lage, rand = [], 30.0
    for (m, _), b in zip(liste, breit):
        lage.append(max(x(m) + (b / 2 + 2 if daneben else 0), rand + b / 2)); rand = lage[-1] + b / 2
    rand = x(1440)                                                         # vor der 24-Uhr-Linie, sonst geht sie durch das Wort
    for i in reversed(range(len(lage))):
        lage[i] = min(lage[i], rand - breit[i] / 2); rand = lage[i] - breit[i] / 2
    schrift = f'style="fill:{TINTE}{f";font-size:{11 * klein:.1f}px" if klein < 1 else ""}"'
    return "".join(ptext(p, y, text, "middle", schrift) for p, (_, text) in zip(lage, liste))


RUECKT = 7                                             # so viele Pixel darf eine Angabe zur Seite, rund 20 Minuten
HOCH_Z = 13


def _zeilen(liste, x) -> list:
    """Jede Angabe steht an ihrer Uhrzeit, höchstens `RUECKT` daneben. Passt sie nicht neben die davor, kommt sie in die Zeile darunter. Je Zeile [(Stelle, Text)]."""
    zeilen, enden = [], []
    breit = lambda text: len(text) * 5.7 + 5
    soll = lambda m, b: min(max(x(m), 30 + b / 2), BLATT_T - b / 2)            # am Rand ganz auf dem Blatt
    stelle = lambda i, m, b: max(soll(m, b), (enden[i] if i < len(enden) else 0) + b / 2)
    for m, text in liste:
        teile = text.split("\n")                                              # was zusammengehört, steht direkt untereinander
        i = next(i for i in range(len(enden) + 1) if all(p - soll(m, b) <= RUECKT and p + b / 2 <= BLATT_T for k, teil in enumerate(teile) for b in [breit(teil)] for p in [stelle(i + k, m, b)]))
        for k, teil in enumerate(teile, i):
            if k == len(zeilen):
                zeilen.append([]); enden.append(0.0)
            p = stelle(k, m, breit(teil)); zeilen[k].append((p, teil)); enden[k] = p + breit(teil) / 2
    return zeilen


def _beschriftung(b, t, wie, x):
    """Die Zeilen für Gramm und für IE, und um wie viele Pixel der Tag dadurch höher wird."""
    essen = []
    for v in (v for v in t.eintraege if v.bolus.gramm):
        um = b.gegessen_ort(v)
        essen.append((kz._minuten(um) if um.date() == t.datum else 0 if um.date() < t.datum else 1439, f"{kz.rund(v.bolus.gramm)} g" + "*" * v.gegen))      # über Mitternacht gegessen: am Rand
    gramm = _zeilen(sorted(essen, key=lambda q: q[0]), x)
    boli = _zeilen(sorted(((kz._minuten(v.ort), f"{ZEICHEN.get(wie.get(v.id), '○')} {_menge(v)}") for v in t.eintraege if v.bolus.einheiten), key=lambda q: q[0]), x)
    return gramm, boli, HOCH_Z * (max(1, len(gramm)) + max(1, len(boli)) - 2)


TAG_X = lambda m: 30 + 474 * m / 1440


def _menge(v):
    """„6,0“, dazu „P“ beim Pen. Kam ein Teil verzögert, „3,0“ und darunter „+ 3,0 in 3 Std.“: In einem Stück wäre es 5 Stunden breit und begänne weit vor der Dosis."""
    m = v.bolus
    return (f"{ie(kz.je2(m.einheiten - m.spaeter))}\n+ {ie(m.spaeter)} in {zahl(m.dauer / 3600, 0, 1)} Std." if m.spaeter else ie(m.einheiten)) + ("" if v.pumpe else " P")


def _kopf(b, t, laut=""):
    """Die Überschrift eines Tags mit allem, was man beim Lesen wissen muss."""
    sensor = ", keine Werte vom Sensor" if not t.werte else f", Sensor nur {kz.rund(len(t.werte) / 12)} von {kz.rund(t.stunden)} Stunden" if t.lueckig else ""
    laenge = "" if abs(t.stunden - 24) < .01 else f", dieser Tag hatte {zahl(t.stunden, 0, 1)} Stunden" + (", doppelte stehen nur einmal in der Kurve" if t.stunden > 24 else "")
    kaputt = ", ".join(x for x in (lesbar.aufzaehlung([f for f in b.unlesbar if f.dosis and f.ab and t.von <= f.ab < t.bis]), "Basalrate" if any("Basalrate" in b.unbekannt(u) for u in (t.von, t.bis - timedelta(seconds=1))) or any(f.art in ("Basalrate", lesbar.IRGENDEINER) and f.ab and t.von <= f.ab < t.bis for f in b.unlesbar if f.weg) else "") if x)
    return tagname(t.datum) + sensor + ("" if t.eintraege else ", nichts eingetragen") + (", besonderer Tag" if t.datum.isoformat() in b.d.besonders else "") + (f", {kaputt} nicht lesbar" if kaputt else "") + laenge + laut


def _tag(b, t, e, wie, umstaende, neben, unten, laut=""):
    x, y = TAG_X, (lambda v: 116 - min(HOCH, v) / HOCH * 108)
    gramm, boli, mehr = _beschriftung(b, t, wie, x)
    s = kasten(30, y(180), 474, y(70) - y(180), BAND) + "".join(strecke(x(u * 60), 8, x(u * 60), 194 + mehr) + ptext(min(x(u * 60), BLATT_T - 19), 208 + mehr, f"{u} Uhr") for u in (0, 6, 12, 18, 24)) + "".join(ptext(26, y(v) + 4, e(v), "end") for v in (70, 180, 350))
    s += f'<path d="{zug(t.zucker, x, y, 16)}" fill="none" stroke="{TINTE}" stroke-width="1.8"/>'
    oben = 148 + HOCH_Z * (max(1, len(gramm)) - 1)
    for name, ab, zeilen in (("g", 134, gramm), ("IE", oben, boli)):
        s += ptext(26, ab, name, "end") + "".join(ptext(p, ab + HOCH_Z * i, text, "middle", f'style="fill:{TINTE}"') for i, z in enumerate(zeilen) for p, text in z)
    s += f'<g transform="translate(0 {mehr})">'
    hoechste = max(r for *_, r, _ in b.basalkurve)
    je = min(26, 28 / hoechste) if hoechste else 26
    ort = lambda z: 1440 if z >= t.bis else kz._minuten(b.uhr.ort(z))         # dieselbe Uhrzeit wie bei Boli und Zucker, auch am Tag der Zeitumstellung
    da = [u for u in b.umstaende if u.ort.date() <= t.datum <= (u.ort_ende or u.ort).date()]
    pods, darueber, woerter = [u.beginn for u in da if u.art == "pod"], "", []
    for von, bis, rate, art in t.basalkurve:
        a = x(ort(von)); c = max(a, x(ort(bis)))                              # im Herbst gibt es eine Stunde zweimal
        if art == "pause":
            neu = [p for p in pods if von - timedelta(minutes=10) <= p <= bis + timedelta(minutes=10)]
            s += kasten(a, 164, max(3, c - a), 28, "#fff", 'stroke="#B3261E"'); woerter.append((ort(bis), "Pod-Wechsel" if neu else "Pause"))
            pods = [p for p in pods if p not in neu]                         # die Pause ist der Wechsel, einmal reicht
        else:
            s += kasten(a, 192 - rate * je, c - a, rate * je, "#A9C4EE" if art == "plan" else "#5E8FD6"); darueber += ptext(a + 5, 188, ie(kz.je2(rate)), "start", f'style="fill:{TINTE}"') if c - a > 30 else ""
    for p in pods:
        s += strecke(x(ort(p)), 164, x(ort(p)), 194, "#B3261E", 'stroke-width="2"'); woerter.append((ort(p), "Pod-Wechsel"))
    s += darueber + _reihe(162, sorted(woerter), x, True) + ptext(26, 190, "Basal", "end", 'font-size="10"') + "</g>"
    note = [u for u in da if u.art != "pod"] if umstaende else []
    s += "".join(f'<g transform="translate({x(kz._minuten(u.ort)) - 6:.1f} 9)"><rect width="12" height="12" rx="3" fill="{TINTE}"/><path d="M3 4.5h6M3 7.5h4" stroke="#fff" stroke-width="1.3"/></g>' for u in note if u.ort.date() == t.datum)
    gesamt, basal, bolus = t.insulin
    q = kz.bereiche(t.werte)
    summen = tabelle(None, [("Insulin", f"<b>{komma1(gesamt)} IE</b>"), ("Basal", komma1(basal) + " IE"), ("Bolus", komma1(bolus) + " IE"), ("Essen", f"{kz.rund(t.gramm)} g"), (f"{e(70)} bis {e(180)}", f"{q['im']} %" if q else "–")])
    return f'<section class="tag1"><h3>{_kopf(b, t, laut)}</h3><div class="tagzeile">{svg(BLATT_T, 212 + mehr, s, tagname(t.datum))}<div>{summen}{_absaetze(neben)}</div></div>{unten}</section>'


# Höhen in Pixeln, dieselben wie in der App (`PLATZ`): Notizen stehen neben der Kurve. Passen sie dort nicht alle, stehen sie darunter, und wird die Seite voll, auf der nächsten. Gekürzt wird nie
SEITE, TAG, NEBEN, NEBEN_BREIT, UNTEN_BREIT, ZEILE, ABSTAND, TITEL = 812, 252, 92, 121, 646, 15, 4, 34
SCHMAL, WEIT = set("iljtfr.,:;'!|()[] "), set("mwMWGOQ–%@")


def umbruch(text, breit) -> list:
    """Teilt Text in Zeilen. Die Breite ist geschätzt, eher zu groß als zu klein: Python kennt die Schrift nicht."""
    laenge = lambda s: sum(3.9 if c in SCHMAL else 9.8 if c in WEIT else 7.6 if c.isupper() else 6.5 for c in s)
    zeilen = [""]
    for wort in text.split():
        if zeilen[-1] and laenge(f"{zeilen[-1]} {wort}") > breit:
            zeilen.append("")
        zeilen[-1] = f"{zeilen[-1]} {wort}".strip()
    return zeilen


def _absaetze(l) -> str:
    return "".join(f'<p class="notiz1">{"<br>".join(map(escape, z))}</p>' for z in l)


def _tage(b, e, wie, umstaende, legende, laut={}) -> list:
    """„Tag für Tag“: höchstens drei Tage je Seite."""
    seiten, frei, tage = [], 0, 0
    def neue_seite():
        nonlocal frei, tage
        seiten.append(""); frei, tage = SEITE, 0
    hoch = lambda zeilen: len(zeilen) * ZEILE + ABSTAND
    def zeit(u, t):
        ende = u.ort_ende and not u.offen and f" bis {f'{u.ort_ende:%H:%M}' if u.ort_ende.date() == t.datum else kurz(u.ort_ende)}"
        return (f"{u.ort:%H:%M}" if u.ort.date() == t.datum else f"seit {kurz(u.ort)}") + (ende or "") + f" {app_daten.UMSTAENDE[u.art]}" + (", ohne Ende" if u.offen else "")
    for t in b.tage:
        texte = [zeit(u, t) for u in sorted(b.umstaende, key=lambda u: u.beginn) if umstaende and u.art != "pod" and u.ort.date() <= t.datum <= (u.ort_ende or u.ort).date()]
        neben = [umbruch(x, NEBEN_BREIT) for x in texte]
        passt = sum(map(hoch, neben)) <= NEBEN
        hoehe = TAG + 18 * ((len(_kopf(b, t, laut.get(t.datum, ""))) - 1) // 84) + _beschriftung(b, t, wie, TAG_X)[2]      # lange Überschriften und volle Tage brauchen mehr Zeilen
        if not seiten or tage == 3 or frei < hoehe:
            neue_seite()
        frei -= hoehe; tage += 1
        unten, weiter = [], False
        def fertig(mehr=False):
            """Hängt den Tag oder seine Fortsetzung an die Seite."""
            zeilen = _absaetze(unten) + ('<p class="notiz1 grau1">weiter auf der nächsten Seite</p>' if mehr else "")
            seiten[-1] += f'<section class="tag1"><h3>{tagname(t.datum)}, Umstände weiter</h3>{zeilen}</section>' if weiter else _tag(b, t, e, wie, umstaende, neben if passt else [[f"{len(texte)} Umstände,", "unter der Kurve"]], zeilen, laut.get(t.datum, ""))
        for text in [] if passt else texte:
            zeilen = umbruch(text, UNTEN_BREIT)
            if frei - hoch(zeilen) < ZEILE + ABSTAND:                          # der Satz „weiter auf der nächsten Seite“ braucht auch Platz
                fertig(True); neue_seite(); unten, weiter = [], True; frei -= TITEL
            unten.append(zeilen); frei -= hoch(zeilen)
        fertig()
    return [s + (legende if "<svg" in s else "") for s in seiten]


LEGENDE_TAGE = "Am Bolus: = etwa wie Loop, ▲ mehr als Loop, ▼ weniger als Loop, ○ nicht verglichen, P: Pen. Gramm mit *: gegen Unterzucker. Kurve: Zucker in {}, grün {} bis {}, über {} am oberen Rand. Blau: Basalrate in IE je Stunde, dunkler: von Hand geändert."


# --- Zusammenbauen ------------------------------------------------------------------------------------
def _papier(teile, tage, muster, titel):
    """`teile`: (Kennung, Überschrift, Inhalt). Das Standardblatt ist mit und ohne die anderen dasselbe."""
    n, aus = len(tage), []
    zeitraum = f"Zeitraum {kurz(tage[0].datum)} bis {kurz(tage[-1].datum)}{tage[-1].datum.year}, {mal(n, 'ganzer Tag', 'ganze Tage')}"
    for i, (k, ueber, inhalt) in enumerate(teile, 1):
        aus.append(f'<article class="papier" data-blatt="{k}"><header><div><h2>{ueber}</h2><p>{zeitraum}</p></div><p>Seite {i} von {len(teile)}</p>{"" if k == "zucker" else f"""<p class="stufe">{STUFE}</p>"""}</header><div class="inhalt1">{inhalt}</div><footer><span>{FUSS}</span><b>{MUSTER.get(muster, "")}</b></footer></article>')
    return f'<!DOCTYPE html><html lang="de"><meta charset="utf-8"><title>{titel}</title><style>{CSS}</style>{"".join(aus)}</html>'


def _zeitraum(d, tage):
    b = kz.Bericht(d, tage)
    if not b.tage:
        raise KeinTag("Es ist noch kein ganzer Tag da. Der Bericht zählt nur ganze Tage, heute nie.")
    return b


def praxis(d, tage=14, umstaende=False, mindest=kz.MINDESTZAHL, blaetter=BLAETTER, ereignisse=None, vergleich=None) -> str:
    """`ereignisse`: schon ausgewertet, mit Pumpenexport. `vergleich`: was der Export anders sagt, wird nur genannt."""
    b, e = _zeitraum(d, tage), Einheit(d.mmol)
    teile = [("zucker", "Zucker", _zucker(b, e))]
    if set(blaetter) != {"zucker"}:
        ereignisse = app_daten.auswerten(d).ereignisse if ereignisse is None else ereignisse
        v = b.loop_und_sie(ereignisse, mindest)
        laut, laut_tage, laut_werte = _laut_pumpe(b, vergleich)
        if "insulin" in blaetter:
            teile += [("insulin", "Insulin und Essen", s) for s in _insulin(b, e, umstaende, laut)]
        if "vorschlag" in blaetter:
            teile.append(("vorschlag", "Loops Vorschlag und ihre Dosis", _vorschlag(b, e, v, mindest, [i for i, (k, _, s) in enumerate(teile, 1) if k == "zucker" or "Zucker rund ums Essen" in s])))
        if "werte" in blaetter:
            teile += [("werte", "Eingestellte Werte", s) for s in _werte(b, e, laut_werte)]
        if "tage" in blaetter:
            zettel = " Zettel über der Kurve: Umstand, steht daneben oder darunter." if umstaende and any(u.art != "pod" for u in b.umstaende) else ""
            legende = f'<p class="legende1">{LEGENDE_TAGE.format(e.name, e(70), e(180), e(HOCH))}{zettel}</p>'
            teile += [("tage", "Tag für Tag", s) for s in _tage(b, e, v["wie"], umstaende, legende, laut_tage)]
    return _papier(teile, b.tage, d.kopf.get("fassung"), "Bericht")


# --- Was die Automatik getan hätte -------------------------------------------------------------
FARBE_ART = {"null": "#9C3F0C", "weniger": "#EA9550", "plan": "#D3D6DA", "mehr": "#6D9FE0", "nicht": "url(#schraeg)"}
SCHRAEG = '<defs><pattern id="schraeg" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="6" height="6" fill="#fff"/><line x1="0" y1="0" x2="0" y2="6" stroke="#51606B" stroke-width="1.6"/></pattern></defs>'
RAND = f'stroke="{GRAU}" stroke-width=".6"'
WARNUNG = "Nichts davon wurde abgegeben. Der PC hat alle 5 Minuten neu gerechnet, was die Automatik in diesem Moment getan hätte. Jeder dieser Durchgänge steht für sich, man darf sie nicht zusammenzählen. Wie der Zucker dann verlaufen wäre, weiß niemand."


def _fluss(kopf, bloecke, erste, weitere) -> list:
    """Verteilt Listen auf Seiten. `bloecke`: (Überschrift, Satz, Spalten, Zeilen). `erste`, `weitere`: Platz in Tabellenzeilen."""
    seiten, frei = [kopf], erste
    for ueber, satz, spalten, zeilen in bloecke:
        offen, name = zeilen, ueber
        while True:
            kosten = 2 + -(-len(satz) // 100) + bool(offen)                    # rund 100 Zeichen je Zeile
            if frei < kosten + min(3, len(offen)):
                seiten.append(""); frei = weitere
            jetzt, offen = offen[:frei - kosten], offen[frei - kosten:]
            seiten[-1] += f"<h3>{name}</h3>" + (f"<p>{satz}</p>" if satz else "") + (tabelle(spalten, jetzt, "zahlen") if jetzt else "")
            frei -= kosten + len(jetzt)
            if not offen:
                break
            name, satz, frei = f"{ueber}, Fortsetzung", "", 0
    return seiten


def _balken(u, namen):
    """Ein liegender Balken für alle Durchgänge, Namen und Zahlen darunter."""
    alle, x, s = sum(u.values()) or 1, 0.0, SCHRAEG
    for i, a in enumerate(au.ARTEN):
        breit, links = PX * u[a] / alle, i * PX / 5
        s += kasten(x, 1, breit - (1.5 if breit > 3 else 0), 22, FARBE_ART[a], RAND); x += breit
        prozent = "unter 1" if u[a] and u[a] / alle < .005 else str(kz.rund(100 * u[a] / alle))
        s += kasten(links, 32, 9, 9, FARBE_ART[a], RAND) + ptext(links + 14, 41, namen[a], "start") + ptext(links + 14, 56, f"{prozent} % ({oft(u[a])})", "start", FETT + f' style="fill:{TINTE}"')
    return svg(PX, 60, s, "Anteil aller Durchgänge")


def _stundenbild(stunden):
    s = SCHRAEG
    for h, je in enumerate(stunden):
        alle, y = sum(je.values()), 118.0
        for a in au.ARTEN:
            hoch = 110 * je[a] / alle if alle else 0
            y -= hoch; s += kasten(pX(60 * h) + 1.2, y, (PX - LINKS - RECHTS) / 24 - 2.4, hoch, FARBE_ART[a], RAND)
    return svg(PX, 136, s + "".join(ptext(pX(60 * h), 132, f"{h} Uhr") for h in range(0, 25, 3)) + "".join(ptext(LINKS - 5, 122 - 1.1 * p, f"{p} %", "end") for p in (0, 50, 100)), "Derselbe Balken je Stunde")


def _lueckentext(b, d):
    """Die Lücken, die in den Zeitraum reichen, jede in voller Länge und getrennt wie in bericht.html."""
    gesendet = app_daten._welt(d.erstellt)
    funk, stumm = ([(a, z) for a, z in l if a < b.tage[-1].bis and z > b.tage[0].von] for l in au.dg.luecken_geteilt([z for z, _ in d.zucker], d.durchgaenge, gesendet, d.beginn))
    def laengste(l):
        a, z = max(l, key=lambda p: p[1] - p[0])
        m = kz.rund((z - a).total_seconds() / 60)
        return f"{f'{m} Minuten' if m < 60 else f'{m // 60}:{m % 60:02d} Stunden'} ab {b.uhr.ort(a):%d.%m. %H:%M}"
    sensor = f" {oft(len(stumm))} kamen auch später keine Werte (Sensorwechsel, oder die App lief nicht), die längste {laengste(stumm)}." if stumm else ""
    if not funk:
        return "Funklücken gab es keine." + sensor if stumm else "Loop bekam nie länger als 16 Minuten keinen neuen Wert."
    z = max(funk, key=lambda p: p[1] - p[0])[1]
    return (f"{oft(len(funk))} bekam Loop länger als 16 Minuten keinen neuen Wert und rechnete nicht. Die längste Lücke: {laengste(funk)}"
            + (" (beim Senden noch offen)." if z == gesendet else ".") + sensor)


def automatik(d, tage=14, grenzen=None, arten=("basal", "bolus"), vergleich=None) -> str:
    """Nur vom PC und immer eine eigene Datei. `grenzen`: andere Werte ausprobieren (max_basal, max_bolus, grenze, bereich)."""
    if d.durchgaenge is None:
        raise KeinTag("Die Datei hat keine Liste durchgaenge. Ohne sie weiß niemand, wann Loop gerechnet hat.")
    b, e, grenzen = _zeitraum(d, tage), Einheit(d.mmol), grenzen or {}
    von, bis = b.tage[0].von, b.tage[-1].bis
    vorher = au.durchgaenge(d, von - timedelta(hours=1), bis, grenzen)      # eine Stunde mehr, nur für die Tiefs gleich nach dem Anfang
    zeilen = [x for x in vorher if x.zeit >= von]
    w, zucker, ort = b.werte(), b._zucker(b.tage[0].von - timedelta(hours=1), b.tage[-1].bis + timedelta(hours=2)), b.uhr.ort
    unklar = b.unbekannt(bis - timedelta(seconds=1))
    def mit(name, feld):
        war = "nicht lesbar" if name in unklar else _wert(name, w[name], e)
        return f"{name.replace('Maximale', 'maximale')} " + (f"{_wert(name, [(0, grenzen[feld])], e)} (eingestellt: {war})" if feld in grenzen else war)
    bereich = "nicht lesbar" if "Korrekturbereich" in unklar else _wert("Korrekturbereich", w["Korrekturbereich"], e)
    if "bereich" in grenzen:
        bereich = f"{e(grenzen['bereich'][0])} bis {e(grenzen['bereich'][1])} (eingestellt: {bereich})"
    werte = ", ".join((mit("Maximale Basalrate", "max_basal"), mit("Maximaler Bolus", "max_bolus"), mit("Sicherheitsgrenze", "grenze"), f"Korrekturbereich {bereich} {e.name}"))
    felder = {"Maximale Basalrate": "max_basal", "Maximaler Bolus": "max_bolus", "Sicherheitsgrenze": "grenze", "Korrekturbereich": "bereich"}
    neu = {a["name"] for a in b.aenderungen()}
    anders = ", ".join(n for n, feld in felder.items() if n in neu and feld not in grenzen)
    anders = f" Im Zeitraum geändert, gerechnet ist jeder Durchgang mit dem Wert von damals: {anders}." if anders else ""
    besondere = [kurz(t.datum) for t in b.tage if t.datum.isoformat() in d.besonders]
    anders += f" Dabei {'ist ein besonderer Tag' if len(besondere) == 1 else 'sind besondere Tage'}: {', '.join(besondere)}" if besondere else ""
    laut, _, uhren = _laut_pumpe(b, vergleich)
    if "ging die Uhr der Pumpe" in uhren:
        laut += " " * bool(laut) + "Vielleicht ging die Uhr der Pumpe zum Teil anders, als in der App steht. Dann ist „Der Plan“ dort verschoben."
    probe, teile, nie = au.probe(zeilen), [], [("nie", "")]
    anzahl = lambda je: tabelle(None, [(escape(k), oft(v)) for k, v in je.items()] or nie, "mal")
    fall = lambda f: (f"{ort(f.tief_um):%d.%m. %H:%M}", e(f.tief), f"{ort(f.von):%H:%M}" + (f" bis {ort(f.bis):%H:%M}" if f.bis != f.von else ""), f.anzahl)
    spalten = (f"unter {e(70)} ab", f"tiefster Wert, {e.name}", "Durchgänge davor", "Anzahl")
    for art in arten:
        basal, u = art == "basal", au.zaehlung(zeilen, art)
        name = "Nur Basalrate" if basal else "Automatischer Bolus"
        namen = {"null": "Basalrate auf 0", "weniger": "weniger als der Plan", "plan": "wie der Plan", "mehr": "mehr als der Plan" if basal else "Bolus dazu", "nicht": "nicht möglich"}
        kopf = (f'<div class="kasten"><p><b>{WARNUNG}</b></p><p>Gerechnet mit: {werte}.{anders}</p></div><p class="legende1">Nur für die Prüfung am PC, solange getestet wird: Loop kennt hier nur das eingetragene Insulin.{" " * bool(laut) + laut}</p>'
                f'<h3>Alle Durchgänge</h3>{_balken(u["alle"], namen)}<h3>Über den Tag, je Stunde</h3>{_stundenbild(u["stunden"])}<div class="zwei"><div><h3>An einer Grenze</h3>{anzahl(u["grenze"])}</div><div><h3>Nicht möglich</h3>{anzahl(u["gruende"])}</div></div><p class="legende1">{_lueckentext(b, d)}</p>')
        # so viele Zeilen braucht der Kopf mehr als sonst, die fehlen dann der Liste auf Seite 1
        voll = max(0, len(u["grenze"]) - 3, len(u["gruende"]) - 3) + max(0, len(umbruch(f"Gerechnet mit: {werte}.{anders}", UNTEN_BREIT)) + len(umbruch(_lueckentext(b, d) + laut, UNTEN_BREIT)) - 4)
        mehr = au.liste_mehr(zeilen, zucker, not basal)
        offen = sum(von <= z < bis for z in au.nicht_beurteilt(vorher, zucker, 2))
        offen = f" {oft(offen)} war der Zucker unter {e(70)}, und es zählt in den 2 Stunden davor kein Durchgang. Warum, steht bei „Nicht möglich“ oder den Lücken." if offen else ""
        bloecke = [(f'{"Hätte mehr gegeben" if basal else "Hätte einen Bolus gegeben"}, und der Zucker war in den 2 Stunden danach unter {e(70)}: {oft(len(mehr))}', "Das sagt nicht, dass es falsch gewesen wäre. Sie hätte alle 5 Minuten neu gerechnet." + offen, spalten, [fall(f) for f in mehr])]
        if basal:                                                          # gesenkt wird immer über die Basalrate, darum steht die Liste nur einmal da
            nicht = [f for f in au.liste_nicht_gesenkt(vorher, zucker) if von <= f.tief_um < bis]      # danach fehlen hier Durchgänge
            unklar = [z for z in au.nicht_beurteilt(vorher, zucker) if von <= z < bis]
            satz = f"{oft(len(unklar))} war der Zucker unter {e(70)}, und es lässt sich nicht sagen: In der Stunde davor zählt kein Durchgang. Warum, steht bei „Nicht möglich“ oder den Lücken. Ab {', '.join(f'{ort(z):%d.%m. %H:%M}' for z in unklar[:6])}{' und öfter' if len(unklar) > 6 else ''}." if unklar else ""
            bloecke.append((f"Zucker unter {e(70)}, und in der Stunde davor hätte sie nicht gesenkt: {oft(len(nicht))}", satz, spalten, [fall(f) for f in nicht]))
            if not grenzen:                                                # mit anderen Grenzen gibt es nichts zu vergleichen
                bloecke.append(("Probe: Rechnet der PC wie Loop?", f'Bei {probe["gleich"]} von {probe["verglichen"]} Durchgängen kommt der PC auf dieselbe Rate wie Loop, höchstens 0,05 IE je Stunde daneben.' + (f' Größter Unterschied: {zahl(probe["groesster"])} IE je Stunde.' if probe["verglichen"] else ""), (), []))
        teile += [("automatik", "Was die Automatik getan hätte", f'<p class="gross1" style="margin-top:4px">Abgabeart „{name}“</p>{s}') for s in _fluss(kopf, bloecke, 14 - voll, 35)]
    return _papier(teile, b.tage, d.kopf.get("fassung"), "Was die Automatik getan hätte")


# --- Dateien ------------------------------------------------------------------------------------
def browser():
    """Chrome oder Edge, beide können eine Seite ohne Fenster als PDF speichern."""
    orte = [os.environ.get(v, "") for v in ("ProgramFiles", "ProgramFiles(x86)", "LOCALAPPDATA")]
    for teil in ("Google/Chrome/Application/chrome.exe", "Microsoft/Edge/Application/msedge.exe"):
        for o in orte:
            if o and (Path(o) / teil).exists():
                return Path(o) / teil
    return None


def pdf(seite, ziel) -> bool:
    exe = browser()
    if exe is None:
        return False
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profil:
        neu = Path(profil) / "bericht.pdf"
        try:
            subprocess.run([str(exe), "--headless=new", "--disable-gpu", "--no-first-run", "--disable-background-networking", "--no-pdf-header-footer", f"--user-data-dir={profil}/p", f"--print-to-pdf={neu}", seite.resolve().as_uri()], capture_output=True, timeout=90)
        except subprocess.TimeoutExpired:
            return False
        if not neu.exists():
            return False
        ziel.write_bytes(neu.read_bytes())
    return True


def mindestzahl(ordner):
    """Ab wie vielen Boli je Tageszeit ein Ergebnis gilt, vom Diabetesteam. Steht in einstellungen.json, sonst gelten 5."""
    datei = ordner / "einstellungen.json"
    wert = auswerten._einstellungen(datei).get("mindestzahl") if datei.exists() else None
    if wert is not None and (isinstance(wert, bool) or not isinstance(wert, int) or wert < 1):
        raise auswerten.Abbruch("einstellungen.json: „mindestzahl“ muss eine ganze Zahl ab 1 sein oder null.")
    return wert or kz.MINDESTZAHL


def erzeuge(ordner, tage=14, umstaende=False, mit_automatik=False):
    """Schreibt die Blätter. Gibt (Dateien, Meldung) zurück."""
    d = auswerten._app_datei(ordner)
    if d is None:
        raise auswerten.Abbruch("Im Ordner liegt keine Datei aus der Testfassung (loop-test-….json).")
    pumpe = auswerten._pumpenexport(ordner, d.hinweise)      # derselbe Vergleich wie in bericht.html: Nach einem fehlenden Bolus zählt nichts
    vergleich = pv.vergleiche(d, pumpe) if pumpe else None
    ergebnis = app_daten.auswerten(d, auswerten._grenzen(ordner, d.mmol), pumpe, vergleich)
    fertig, ohne = [], False
    for name, html in [("praxisbericht", praxis(d, tage, umstaende, mindestzahl(ordner), ereignisse=ergebnis.ereignisse, vergleich=vergleich))] + ([("automatik", automatik(d, tage, vergleich=vergleich))] if mit_automatik else []):
        seite = ordner / f"{name}.html"
        try:
            seite.write_text(html, encoding="utf-8")
            fertig.append(seite)
            if pdf(seite, seite.with_suffix(".pdf")):
                fertig.append(seite.with_suffix(".pdf"))
            else:
                ohne = True
                seite.with_suffix(".pdf").unlink(missing_ok=True)             # sonst bleibt das vom letzten Mal liegen und geht vielleicht hinaus
        except PermissionError as f:
            raise auswerten.Abbruch(f"{Path(f.filename).name} ist noch offen. Bitte schließen und nochmal starten.") from f
    meldung = ["Es gibt kein PDF, denn Chrome oder Edge fehlt oder hat nicht geantwortet. Die Seite lässt sich im Browser drucken."] if ohne else []
    if ergebnis.hinweise:
        n = len(ergebnis.hinweise)
        meldung.append(f"{mal(n, 'Hinweis', 'Hinweise')} zu den Daten {'steht' if n == 1 else 'stehen'} in bericht.html, den schreibt Auswerten.bat. Bitte ansehen, bevor der Bericht zur Praxis geht.")
    return fertig, "\n".join(meldung)


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    p = argparse.ArgumentParser(description="Bericht fürs Diabetesteam aus der Datei der Testfassung")
    p.add_argument("ordner", nargs="?", default=Path(__file__).parent / "daten", type=Path)
    p.add_argument("--tage", type=int, default=14, choices=(7, 14, 30, 90))
    p.add_argument("--umstaende", action="store_true", help="Sport, krank, Periode und so weiter mit in den Bericht. Vorher fragen")
    p.add_argument("--automatik", action="store_true", help="dazu eine eigene Datei: was die Automatik getan hätte")
    p.add_argument("--nicht-oeffnen", action="store_true")
    a = p.parse_args()
    try:
        fertig, meldung = erzeuge(a.ordner, a.tage, a.umstaende, a.automatik)
    except (auswerten.Abbruch, einlesen.EinleseFehler) as f:
        print(f"\nAbgebrochen: {f}")
        return 1
    print("\nFertig. Der Bericht liegt hier:\n" + "\n".join(str(f.resolve()) for f in fertig) + (f"\n{meldung}" if meldung else ""))
    if not a.umstaende:
        print("Umstände wie Sport oder krank stehen nicht drin. Mit --umstaende kommen sie dazu, frag die Testperson vorher.")
    if not a.nicht_oeffnen:
        webbrowser.open(fertig[-1].resolve().as_uri())
    return 0


if __name__ == "__main__":
    sys.exit(main())
