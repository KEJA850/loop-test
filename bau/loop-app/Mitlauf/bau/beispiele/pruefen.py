"""Prüft alle Beispiele gegen bruecke.schema.json und gegen das Modell des Kerns.

Dazu: Hat jede Aktion und jedes Blattfeld aus bau/seite/regeln.js seinen Platz?

Aufruf:  python -B -X utf8 pruefen.py               prüft, Ende mit 0 oder 1
         python -B -X utf8 pruefen.py --ergebnisse  schreibt ergebnis/ neu, danach von Hand durchlesen
"""
import copy
import json
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import modell_kern as m  # noqa: E402
import regeln_lesen as regeln  # noqa: E402

HIER = m.ORDNER
DATEIEN = ("sicherung", "protokoll", "gesendet", "eigenes", "start")
LISTEN = ("eintraege", "pumpe", "fingertests", "werte", "insulin", "pumpenuhr", "umstaende", "notizen", "tage")
OHNE_ANTWORT = {"sichern", "gezeichnet", "fehler_melden"}


def lies(pfad):
    return json.load(open(os.path.join(HIER, pfad), encoding="utf-8"))


def kern_aus(lage):
    u, post = lage["umgebung"], []
    platte = m.Platte({"protokoll.json": json.dumps(lage["protokoll"])})
    platte.scheitert = {"protokoll.json": u.get("start_scheitert", 0)}      # so oft misslingt das Schreiben beim App-Start
    kern = m.Kern(platte, m.umgebung_aus(u), lambda t: post.append(json.loads(t)))
    platte.scheitert = {}
    return kern, post


def unterschied(vor, nach):
    """Was sich auf der Platte geändert hat, ohne die Zeit des Schreibens und die Liste der Nummern."""
    d = {k: [x for i, x in enumerate(nach[k]) if i >= len(vor[k]) or vor[k][i] != x] for k in LISTEN}
    d = {k: v for k, v in d.items() if v}
    weg = [t for t in vor["tage"] if t not in nach["tage"]]
    if weg:
        d["tage_weg"] = weg
    return {**d, **{k: nach[k] for k in ("stand", "test_beginn", "einrichtung", "merker", "rest") if vor[k] != nach[k]}}


def pruefe_beispiel(b, ergebnisse):
    """Gibt den Fehler als Text zurück oder None."""
    x, soll = lies(b["datei"]), b["erwartet"]
    if b["art"] in DATEIEN + ("nur_form",):
        name = "auftrag." + x["auftrag"] if b["art"] == "nur_form" else b["art"]
        f = m.schema_fehler({"$ref": "#/$defs/" + name}, x)
        ist = {"ok": f is None, **({} if f is None else {"grund": f[0], "was": f[1].lstrip(".")})}
    elif b["art"] == "stand":
        f = m.pruefe_stand(x)
        ist = {"ok": f is None, **({} if f is None else {"grund": f[0], "was": f[1]})}
    else:
        kern, post = kern_aus(lies(f"lage/{b['lage']}.json"))
        if b.get("vorher"):
            kern.empfange(json.dumps(lies(b["vorher"])))
        for s in b.get("schritte", []):      # was davor geschah: ein Auftrag oder ein gelungenes Senden
            if "gesendet" in s:
                kern.gesendet(s["gesendet"]["mit"], s["gesendet"]["aus_ende"])
            else:
                kern.empfange(json.dumps(lies(s["auftrag"])))
        vor, platte_vor = copy.deepcopy(kern.p), dict(kern.platte.dateien)
        post.clear()
        if b["art"] == "intern":
            f = m.schema_fehler({"$ref": "#/$defs/intern.zahl_eintragen"}, x)
            ist = {"ok": True} if f is None and kern.zahl_eintragen(x) else {"ok": False, "grund": "verworfen", "was": None}
        else:
            kern.empfange(json.dumps(x))
            antwort = next((p["antwort"] for p in post if p["antwort"]), None)      # danach kommt vielleicht noch ein Stand von selbst
            if antwort and antwort["nummer"] != x.get("nummer"):
                return "Die Antwort trägt nicht die Nummer des Auftrags"
            ohne = "Auftrag ohne Nummer" in kern.startzeilen
            ist = {"ok": False, "grund": "feld", "was": "nummer"} if ohne else {"ok": True} if antwort is None else {k: antwort[k] for k in ("ok", "schon_gebucht", "geschrieben", "grund", "was")}
            if bool(post) != (x.get("auftrag") not in OHNE_ANTWORT) and ist["ok"]:
                return "Antwort fehlt oder ist zu viel"
        for p in post:
            f = m.pruefe_stand(p)
            if f:
                return f"Der Stand in der Antwort passt nicht: {f}"
        if not ist["ok"] and (kern.p != vor or kern.platte.dateien != platte_vor):
            return "Abgelehnt, aber etwas hat sich geändert"
        if b.get("vorher") == b["datei"] and kern.platte.dateien.get("start.json") != platte_vor.get("start.json"):
            return "Dasselbe `laden` zählt als neuer Versuch"
        if ist["ok"] and x.get("auftrag") == "sichern":      # die eigene kleine Datei steht nicht in ergebnis/
            jetzt = kern.platte.lies("sicherung.json")
            if (kern.platte.dateien != platte_vor) if b.get("ueberholt") else jetzt != {"format": 1, **x["inhalt"]}:
                return "In sicherung.json steht das Falsche"
        pfad = "ergebnis/" + os.path.basename(b["datei"])
        d = unterschied(vor, kern.p)
        da = os.path.exists(os.path.join(HIER, pfad))
        if ist["ok"] and (d or da and not ergebnisse):
            if ergebnisse:
                open(os.path.join(HIER, pfad), "w", encoding="utf-8", newline="\n").write(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
            elif not da or lies(pfad) != d:
                return "Auf der Platte steht etwas anderes als in " + pfad
    for k, v in soll.items():
        if ist.get(k) != v:
            return f"erwartet {soll}, gekommen {ist}"
    return None


def pruefe_vollstaendig(liste):
    fehler = []
    da = {f"{o}/{f}" for o in ("gut", "schlecht") for f in os.listdir(os.path.join(HIER, o))}
    fehler += [f"{x} steht nicht in liste.json" for x in da - {b["datei"] for b in liste}] + [f"{x} fehlt" for x in {b["datei"] for b in liste} - da]
    for name in m.SCHEMA["x-auftraege"]:
        for ordner in ("gut/", "schlecht/"):
            if not any(b["datei"].startswith(ordner) and b["art"] in ("auftrag", "nur_form") and lies(b["datei"]).get("auftrag") == name for b in liste):
                fehler.append(f"{name}: kein Beispiel in {ordner}")
    kam = {b["erwartet"].get("grund") for b in liste}
    for g in m.SCHEMA["x-gruende"]:
        if g not in kam and g not in ("speichern", "beschaeftigt"):      # die zwei hängen an Platte und iPhone, siehe ablaeufe.py
            fehler.append(f"Ablehnung {g}: kein Beispiel")
    return fehler


def pruefe_streng(liste):
    """Jedes gute Beispiel muss durchfallen, sobald ein Feld fehlt oder eines zu viel da ist."""
    fehler, zahl = [], 0

    def orte(x, weg=()):
        if isinstance(x, dict):
            yield weg, x
            for k, v in x.items():
                yield from orte(v, weg + (k,))
        elif isinstance(x, list):
            for i, v in enumerate(x[:2]):
                yield from orte(v, weg + (i,))

    for b in liste:
        x = lies(b["datei"])
        if not b["erwartet"]["ok"] or b["art"] == "intern":
            continue
        name = {"auftrag": "auftrag." + x.get("auftrag", ""), "nur_form": "auftrag." + x.get("auftrag", "")}.get(b["art"], b["art"])
        for weg, teil in list(orte(x)):
            for k in [*teil, None]:
                y = copy.deepcopy(x)
                ziel = y
                for w in weg:
                    ziel = ziel[w]
                if k is None:
                    ziel["zu_viel"] = 1
                else:
                    del ziel[k]
                frei = weg[-1:] in (("neu",), ("zeiten",), ("felder",)) or name in ("auftrag.einrichtung_setzen", "auftrag.aussehen_setzen") and weg == ("inhalt",)
                if name == "protokoll" and weg[:2] == ("rest", "inhalt") or name == "gesendet" and weg[:2] == ("zuletzt", "inhalt"):
                    continue      # den Inhalt von `rest` prüft der Kern für sich (2.3), das ist hier „sicherung“
                zahl += 1
                if m.schema_fehler({"$ref": "#/$defs/" + name}, y) is None and not (frei and k is not None):
                    fehler.append(f"{b['datei']}: {'zusätzliches Feld' if k is None else 'fehlendes ' + str(k)} bei {weg} fällt nicht auf")
    return fehler, zahl


def pruefe_aktionen():
    """Steht jede Aktion aus regeln.js in aktionen.json, dazu die, die es nur am PC gibt? Dort wird nur gelesen."""
    tabelle = lies("aktionen.json")
    fehler = [f"{a}: Auftrag {n} gibt es nicht" for a, z in tabelle.items() for n in z["auftrag"] if n not in m.SCHEMA["x-auftraege"]]
    benutzt = {n for z in tabelle.values() for n in z["auftrag"]} | {"laden", "stand_holen", "sichern", "sicherung_verwerfen", "gezeichnet", "fehler_melden"}
    fehler += [f"Auftrag {n} kommt in keiner Aktion vor" for n in m.SCHEMA["x-auftraege"] if n not in benutzt]
    seite, pc, ohne = regeln.aktionen()
    fehler += [f"Knopf {n} in regeln.js hat keine Aktion" for n in sorted(ohne)]
    fehler += [f"Aktion {n} fehlt in aktionen.json" for n in sorted((seite | pc) - set(tabelle))] + [f"Aktion {n} gibt es in bau/seite nicht" for n in sorted(set(tabelle) - seite - pc)]
    fehler += [f"Aktion {n} gibt es nur am PC, in aktionen.json steht ein Auftrag" for n in sorted(pc - seite) if tabelle.get(n, {}).get("auftrag")]
    return fehler, len(tabelle)


def platz_im_schema(platz):
    x = m.SCHEMA["$defs"]["sicherung.inhalt"]
    for teil in platz.split("."):
        x = x.get("properties", {}).get(teil)
        if x is None:
            return False
    return True


def pruefe_blattfelder():
    """Hat alles, was sich ein offenes Blatt merkt, seinen Platz in der Sicherung oder einen Grund, warum nicht?"""
    tabelle = lies("blattfelder.json")
    felder, da = tabelle["felder"], regeln.blattfelder()
    fehler = [f"S.{n} aus regeln.js fehlt in blattfelder.json" for n in sorted(da - set(felder))] + [f"S.{n} gibt es in regeln.js nicht mehr" for n in sorted(set(felder) - da)]
    for name, x in felder.items():
        fehler += [f"S.{name}: Platz {p} gibt es im Schema nicht" for p in x["platz"] if not platz_im_schema(p)]
        if not x["platz"] and not x.get("wird nicht gesichert, weil"):
            fehler.append(f"S.{name}: weder Platz noch Grund")
    fehler += [f"S.{n} ist eine Zeit und hat keinen Platz unter zeiten" for n in sorted(regeln.zeitfelder()) if not any(p.startswith("zeiten.") for p in felder.get(n.split(".")[0], {"platz": []})["platz"])]
    inhalt = m.SCHEMA["$defs"]["sicherung.inhalt"]["properties"]
    benutzt = {p for x in felder.values() for p in x["platz"]} | {"zeiten.uhr_beantwortet"}      # den setzt erst die Brücke
    fehler += [f"{teil}.{k} im Schema füllt niemand" for teil in ("zeiten", "felder") for k in inhalt[teil]["properties"] if f"{teil}.{k}" not in benutzt]
    fragen = {k for k in inhalt["frage"]["anyOf"][0]["properties"]["tu"]["enum"]}
    for wo, menge in (("im Schema", fragen), ("in blattfelder.json", set(tabelle["rueckfrage_kommt_von"]))):
        fehler += [f"Rückfrage {n} fehlt {wo}" for n in sorted(regeln.rueckfragen() - menge)] + [f"Rückfrage {n} steht {wo}, gibt es aber nicht" for n in sorted(menge - regeln.rueckfragen())]
    blaetter = set(inhalt["blatt"]["anyOf"][0]["enum"]) | set(tabelle["blaetter_die_nicht_wiederkommen"])
    fehler += [f"Blatt {n} fehlt im Schema" for n in sorted(regeln.blaetter() - blaetter)]
    return fehler, len(felder)


def main():
    liste, ergebnisse = lies("liste.json"), "--ergebnisse" in sys.argv
    if ergebnisse:
        os.makedirs(os.path.join(HIER, "ergebnis"), exist_ok=True)
    fehler = pruefe_vollstaendig(liste)
    for b in liste:
        f = pruefe_beispiel(b, ergebnisse)
        if f:
            fehler.append(f"{b['datei']}: {f}")
    streng, zahl = pruefe_streng(liste)
    akt, aktionen = pruefe_aktionen()
    blatt, blattfelder = pruefe_blattfelder()
    fehler += streng + akt + blatt
    for f in fehler:
        print("FEHLER", f)
    print(f"{len(liste)} Beispiele, {sum(b['erwartet']['ok'] for b in liste)} gute und {sum(not b['erwartet']['ok'] for b in liste)} abzulehnende, "
          f"{len(m.SCHEMA['x-auftraege'])} Aufträge, {zahl} Verstümmelungen, {aktionen} Aktionen, {blattfelder} Blattfelder: {'alles in Ordnung' if not fehler else str(len(fehler)) + ' Fehler'}")
    return 1 if fehler else 0


if __name__ == "__main__":
    sys.exit(main())
