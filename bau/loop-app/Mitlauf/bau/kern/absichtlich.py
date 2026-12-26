"""Baut absichtlich Fehler in den Kern ein und schaut, ob die Tests es merken.

Aufruf in Ubuntu:  taskset -c 0-3 nice -n 19 python3 -B absichtlich.py                  alles, Ende mit 0 oder 1
                   taskset -c 0-3 nice -n 19 python3 -B absichtlich.py --datei Ablage   nur Dateien mit diesem Namen, mehrere mit Komma
                   taskset -c 0-3 nice -n 19 python3 -B absichtlich.py --offen          nur, was beim letzten Lauf unbemerkt blieb
                   taskset -c 0-3 nice -n 19 python3 -B absichtlich.py --stichprobe 8   nur jeder achte Fehler
                   ... --teil 1/6 [--minuten 9]                                        in Teilen, das Ergebnis jedes Teils steht in teile/ und
                   ... --zusammen                                                      zählt alle Teile zusammen

Verändert wird nur eine Kopie unter /root/kern-bau/absichtlich. Je Fehler wird eine Stelle verstellt:
  zahl      jede Zahl um 1 grösser und um 1 kleiner
  vergleich jeder Vergleich: Grenze verschoben und umgedreht
  logik     und/oder, nicht, wahr/falsch, plus/minus, erstes/letztes, kleinstes/grösstes, Bereiche
  zeile     jede Zeile einmal weg, jeder guard- und if-Block einmal ganz weg
Danach muss mindestens ein Test rot sein, abstürzen oder hängen bleiben.
Was nicht übersetzt, zählt nicht. Was nichts bedeutet, steht unten in GLEICH, jede Stelle mit Grund.
"""
import argparse
import collections
import concurrent.futures
import hashlib
import json
import os
import queue
import random
import re
import shutil
import subprocess
import sys
import time

HIER = os.path.dirname(os.path.abspath(__file__))
BAU = os.environ.get("ABSICHTLICH_BAU", "/root/kern-bau/absichtlich")
STAND = "/root/kern-bau/absichtlich-offen.json"
MITSCHRIFT = "/root/kern-bau/absichtlich-mitschrift.jsonl"
ARBEITER = 4
ZEITGRENZE = 45      # für die Tests, die zu einer Datei gehören. Für alle zusammen gilt das Vierfache dessen, was sie ohne Fehler brauchen

# Diese Tests kommen zuerst, dann ist nach Sekunden klar, ob es einer merkt. Bleiben sie grün, laufen alle.
ZUERST = [
    ("Regeln/Loopsoll", "LoopsollTests"), ("Regeln/Tagesplan", "LoopsollTests"), ("Regeln/Umstellungen", "LoopsollTests,HandlungTests"), ("Regeln/", "HandlungTests"),
    ("Kern/Rechenreihe", "WeckerTests,KernAblaufTests"), ("Kern/Zonen", "StandTests"), ("Kern/Nachricht", "StandTests"), ("Kern/Standbau", "StandTests"), ("Kern/Gesendet", "StandTests"), ("Kern/", "KernAblaufTests"),
    ("Daten/", "DatendateiTests"), ("Grundlage/Zeit/", "ZeitpunktTests,TagTests,ZeitzonenlisteTests"), ("Grundlage/", "EchtePlatteTests,ZeilendateiTests"),
    ("Vertrag/", "VertragTests,FormatTests"), ("Zeit/", "ZeitpunktTests,TagTests,ZeitzonenlisteTests"), ("Speicher/", "AblageTests,FormatTests,EchtePlatteTests,ZeilendateiTests"),
    ("Auftraege/Waechter", "WaechterTests"), ("Auftraege/Buchhalter", "EingabeTests"), ("Auftraege/OffeneEingabe", "KernAblaufTests"), ("Auftraege/", "AuftragTests,HandlungTests"), ("Protokoll/", "ProtokollTests"),
]

# Der erste rote Test reicht, danach ist Schluss.
SOFORT_ENDE = """import Foundation
import XCTest

final class SofortEnde: XCTestObservation {
    func testCase(_ testCase: XCTestCase, didFailWithDescription description: String, inFile filePath: String?, atLine lineNumber: Int) {
        print("ROT \\(testCase.name)")
        fflush(nil)
        _exit(7)
    }
}

XCTestObservationCenter.shared.addTestObserver(SofortEnde())
"""

# (Datei, Text der Zeile oder ein Teil davon, Art des Fehlers oder None für alle, Grund)
GLEICH = [
    ("Abstand.swift", "grenze = 18 * 3600", "18 * 3601", "Es gelten nur ganze Minuten, und die nächste liegt erst bei 64.860 Sekunden."),
    ("Dauer.swift", "grenze = 1_000_000_000_000_000", "zahl", "Irgendeine Zahl weit über jeder echten Dauer. Eins mehr oder weniger ist gleich."),
    ("Dauer.swift", "anzahl < 0 ? -grenze : grenze", None, "Bei 0 und 1 läuft das Malnehmen nie über, die Zeile kommt dort nicht dran."),
    ("Zeitpunkt.swift", "* 1000 + 0.001)", "zahl", "Der Spielraum gegen die Ungenauigkeit von Date. Doppelt oder halb so viel reicht auch."),
    ("Zeitpunkt.swift", "einTag: TimeInterval = 86_400", "zahl", "Nur zum Nachsehen vor und nach einer Umstellung. Eine Sekunde mehr oder weniger ist gleich."),
    ("Zeitpunkt.swift", "abs(roh) < 1e13", None, "Nur ein Riegel vor dem Umwandeln in eine ganze Zahl. Die echte Grenze prüft danach das Jahr."),
    ("Zeitpunkt.swift", "case Zeichen.strich where sekunden > 0:", "> 1", "Ein Abstand hat immer ganze Minuten, 1 Sekunde gibt es nicht."),
    ("Ablage.swift", "continue", "break", "Danach kommt in der Schleife nichts mehr, beides geht zum nächsten."),
    ("Ablage.swift", "altesFormat = nil", "zeile", "Die Kopie gibt es dann schon mit genau diesem Inhalt. Es wird nur einmal öfter nachgesehen."),
    ("EchtePlatte.swift", ">= 0 else {", ">= 1", "Nummer 0 ist immer schon vergeben (Eingabe des Programms), eine Datei bekommt sie nie."),
    ("EchtePlatte.swift", ">= 0 else {", "> 0", "Nummer 0 ist immer schon vergeben (Eingabe des Programms), eine Datei bekommt sie nie."),
    ("EchtePlatte.swift", "case ohne", None, "PC: Den Dateischutz gibt es nur auf iOS."),
    ("EchtePlatte.swift", "setzeSchutz(name)", None, "PC: Den Dateischutz gibt es nur auf iOS."),
    ("EchtePlatte.swift", "stufe", None, "PC: Den Dateischutz gibt es nur auf iOS."),
    ("EchtePlatte.swift", "F_FULLFSYNC", None, "PC: Den Befehl gibt es nur bei Apple."),
    ("EchtePlatte.swift", "return true", None, "PC: Gehört zum Befehl, den es nur bei Apple gibt."),
    ("EchtePlatte.swift", "throw Plattenfehler(aus: error)", "zeile", "PC: Beim Dateischutz gibt es das nur auf iOS. Beim Ordner sieht er gleich danach selbst nach und wirft auch."),
    ("EchtePlatte.swift", "angaben.st_mode & S_IFMT == S_IFDIR", "zeile", "Nur für den Fall, dass Foundation einen Fehler verschweigt. Das lässt sich nicht herbeiführen."),
    ("EchtePlatte.swift", "var puffer = [UInt8]", None, "Was darin steht, wird überschrieben, und die Größe ändert nur, in wie vielen Stücken er liest."),
    ("EchtePlatte.swift", "(Data(puffer.prefix(anzahl)), 0)", "zahl", "Kommt ein Stück, sieht niemand auf die Nummer."),
    ("Ablage.swift", "guard case .bereit(.some) = zustand", "zeile", "Ohne Datei scheitert das Umbenennen, dann passiert auch nichts."),
    ("Protokoll.swift", "testBeginn: nil,", "zeile", "Leer ist ohnehin der Anfangswert."),
    ("Loopsoll.swift", "abs(rate - planrate) >= 1e-9", "1e-", "Raten sind Vielfache von 0,0005 IE/h. Jede winzige Zahl trennt gleich von ungleich."),
    ("Loopsoll.swift", "abs(rate - planrate) >= 1e-9", "> 1e-9", "Genau so weit liegen zwei Raten nie auseinander."),
    ("Loopsoll.swift", "let grenze = wert(.maximaleBasalrate", "logik", "Eine Zeile mit einer Zahl, das erste ist auch das letzte."),
    ("Loopsoll.swift", "grenze: grenze ?? 0", "zahl", "Nach der Einrichtung gibt es immer eine maximale Basalrate."),
    ("Loopsoll.swift", "istGleichzeitig(grenze) ?? true", "logik", "Die Liste ist nie leer, sie beginnt mit dem Beginn."),
    ("", r"=\w+: nil,?", "zeile", "Leer ist ohnehin der Anfangswert."),
    ("", ".first(where: { $0.id == ", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("", ".first(where: { $0.jetzt.id == ", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("", ".first(where: { $0.id.uuidString == bezug.id", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("", ".first(where: { $0.jetzt.id.uuidString == bezug.id", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("", ".first { $0.id == ", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("", ".first { $0.jetzt.id == ", ".last", "Jede Kennung gibt es nur einmal, das prüft schon das Lesen."),
    ("JSONLeser.swift", "tiefste", None, "Irgendeine Grenze weit über allem im Vertrag. Eins mehr oder weniger ist gleich."),
    ("JSONLeser.swift", "leser.wert(tiefe: 0)", "zahl", "Dieselbe Grenze."),
    ("EintragAuftraege.swift", "genau = 1e-9", "zahl", "Mengen liegen 0,05 auseinander, jede winzige Zahl trennt sie."),
    ("EintragAuftraege.swift", "zeit.istVor($0) } ?? false", "logik", "36 Stunden zurück gibt es immer."),
    ("ZahlEintragen.swift", "1e-6", "zahl", "Der Spielraum gegen Rechenfehler. Doppelt oder halb so viel reicht auch."),
    ("Rechenreihe.swift", "letzterLauf += 1", "+= 2", "Es muss nur jedes Mal eine andere Nummer sein."),
    ("Rechenreihe.swift", "letzterLauf += 1", "-= 1", "Es muss nur jedes Mal eine andere Nummer sein."),
    ("Zonen.swift", "schritt: TimeInterval = 6 * 3600", "zahl", "Nur feiner als der Abstand zweier Umstellungen."),
    ("Kern.swift", ".plus(.tausendstel(50))", None, "Ein kleiner Zuschlag, damit er nicht kurz zu früh nachsieht. Dann stellte er sich noch einmal."),
    ("Kern.swift", "max(0.05, rest.inSekunden)", "zahl", "Mindestens ein Augenblick, falls die Frist schon um ist."),
    ("Buchhalter.swift", "beendet.jetzt.ohneVergleich = .unklar", "zeile", "Solange gerechnet wird, steht das schon so da. Nur zur Sicherheit."),
    ("Buchhalter.swift", "beendet.jetzt.loop = nil", "zeile", "Solange gerechnet wird, steht dort ohnehin nichts. Nur zur Sicherheit."),
    ("Kern/Kern.swift", "=return false", "logik", "Drei Stellen, die nur drankommen, wenn das Protokoll nicht lesbar ist, die Uhr nach dem Jahr 2099 steht oder ein schon angenommener Auftrag kein JSON wäre."),
    ("Vertrag.swift", "schritte.rounded()) <= 1e-6", None, "Der Spielraum gegen Rechenfehler. Doppelt oder halb so viel reicht auch."),
    ("Vertrag.swift", "contains(regel) ?? true", "logik", "Den eingebauten Vertrag gibt es immer, das prüft ein eigener Test."),
    ("Vertrag.swift", "continue", "break", "Gibt es für eine Stelle keine Regel, gibt es auch für die nächsten keine."),
    ("Rechenreihe.swift", "abgeglichenBis = -1", None, "Vor dem ersten Abgleich ist ohnehin noch nichts gelesen."),
    ("Rechenreihe.swift", "verlangt = 0", None, "Vor dem ersten Abgleich ist ohnehin noch nichts gelesen."),
    ("Rechenreihe.swift", "verlangt += 1", "+= 2", "Die Zahl muss nur steigen."),
    ("Rechenreihe.swift", ".sorted { $0.value.nummer", None, "Nur damit die Reihenfolge jedes Mal dieselbe ist. Alle enden gleich."),
    ("WennDa.swift", "self.wrappedValue = wrappedValue", "zeile", "Leer ist ohnehin der Anfangswert, und nur damit wird er gerufen."),
    ("EintragAuftraege.swift", "abs(links - rechts) < genau", "vergleich", "Genau so weit liegen zwei Mengen nie auseinander."),
    ("EintragAuftraege.swift", "links > rechts + genau", ">=", "Genau so weit liegen zwei Mengen nie auseinander."),
    ("EintragAuftraege.swift", "=return", "zeile", "Danach kommt nur noch, was es bei „Nur Essen“ nicht gibt."),
    ("EinrichtungAuftraege.swift", "einrichtung.werte.first {", ".last", "Jeden Wert gibt es dort nur einmal."),
    ("WertAuftraege.swift", "zeile.zahlen.first ?? 0", "zahl", "Eine Zeile ohne Zahl lässt der Vertrag nicht durch."),
    ("Standbau.swift", "Self.lernzeit } ?? false", "logik", "Nach der Einrichtung gibt es immer einen Testbeginn."),
    ("Protokoll.swift", "(1...1_000_000_000).contains(stand)", "(0...", "Den unteren Rand prüft schon der Vertrag."),
    ("Kern.swift", "var antwortet = true", "logik", "Wird danach immer gesetzt."),
    ("Kern.swift", "let zustand = buch.zustand", "zeile", "Dann nimmt er die Eigenschaft gleichen Namens, mit demselben Inhalt."),
    ("Kern.swift", "sendestand = (p.stand, neu)", "zeile", "Nur gemerkt, damit es schneller geht."),
    ("Kern.swift", "return sendestand.inhalt", "zeile", "Nur gemerkt, damit es schneller geht."),
    ("Kern.swift", "if let gesendet {", "zeile", "Nur gemerkt, damit es schneller geht."),
    ("Kern.swift", "Stand nicht darstellbar", None, "Dafür müsste ein Stand eine kaputte Zahl enthalten. Die sind vorher abgefangen."),
    ("Kern.swift", "min(max(gelesen.versuche, 0), 1_000)", "zahl", "Nur ein Deckel gegen Unsinn in der Datei. Gefragt wird, ob es mehr als zwei sind."),
    ("Zonen.swift", "timeIntervalSince1970 * 1000)", "zahl", "Nur wo die Suche beginnt. Ein paar Tage weiter gibt es dieselbe eine Umstellung."),
    ("EintragAuftraege.swift", "als: stand.dosis ?? 0)", "zahl", "Ohne Dosis gibt es nur „Nur Essen“, und dort kommt die Zeile nicht dran."),
    ("Vertrag.swift", "werte.sorted(by: { $0.key < $1.key })", "vergleich", "Zwei Felder heißen nie gleich."),
    ("Kern.swift", "if let sendestand, sendestand.stand == p.stand", "zeile", "Nur gemerkt, damit es schneller geht."),
    ("Kern/Kern.swift", "=return gesendet", "zeile", "Nur gemerkt, damit es schneller geht."),
    ("Ablage.swift", "gelesene = Array((gelesene + [daten])", None, "Nur gemerkt, was schon geprüft ist, damit es schneller geht."),
    ("Rechenreihe.swift", "letzterLauf = 0", None, "Es muss nur jedes Mal eine andere Nummer sein."),
    ("EintragAuftraege.swift", "alt.essenAbstand ?? 0", "zahl", "Eine Mahlzeit hat immer eine Zeit fürs Essen, das prüft schon der Vertrag."),
    ("Buchhalter.swift", 'eingabe.teile.first(where: { $0.teil == "haupt" })', ".last", "Jeden Teil gibt es in einem Blatt höchstens einmal."),
    ("Vertrag.swift", "alle.first { $0.grund == .grenze }", ".last", "Dieselbe Stelle und derselbe Grund sind gleich, egal welcher davon."),
    ("WennDa.swift", "try OderNull(wrappedValue: wrappedValue ?? nil)", "zeile", "Swift verlangt die Funktion, ruft aber immer die genauere darunter auf."),
    ("Protokoll.swift", "guard !zeitzonen.staende.isEmpty", "zeile", "Eine leere Liste lässt schon der Vertrag nicht durch."),
    ("Datendatei.swift", "$0.offset) < (", "vergleich", "Zwei Plätze in der Liste sind nie gleich."),
    ("Notizendatei.swift", "$0.offset) > (", "vergleich", "Zwei Plätze in der Liste sind nie gleich."),
    ("Durchgangszeile.swift", "mitNullen(tag.jahr, stellen: 4)", "stellen: 3", "Ein Jahr hat hier immer vier Stellen."),
    ("EintragAuftraege.swift", "als: dosis ?? 0)", "zahl", "Ohne Dosis gibt es nur „Nur Essen“, und dort lässt der Vertrag nichts Verzögertes zu."),
    ("Umschlag.swift", "format == Inhalt.format ? daten : nil", None, "Nur welcher Text verglichen wird. Mit beiden kommt dasselbe heraus, mit dem gelesenen schneller."),
    ("Rechenreihe.swift", "rechnungen.map { ($0.key, $0.value.nummer) }", "vergleich", "Das liest nur anschluss.py. Die Reihenfolge ist dort egal."),
    ("Kern.swift", "schloss.lock()", "zeile", "Schützt vor gleichzeitigem Zugriff. Das lässt sich nicht verlässlich herbeiführen."),
    ("Kern.swift", "schloss.unlock()", "zeile", "Schützt vor gleichzeitigem Zugriff. Das lässt sich nicht verlässlich herbeiführen."),
    ("Tagesplan.swift", "zeile.zahlen.first", ".last", "Nur Pläne mit einer Zahl je Zeile kommen hierher."),
    ("Tagesplan.swift", "?.wert ?? 0", "zahl", "Die erste Zeile gilt ab Mitternacht, es passt immer eine."),
    ("Staende.swift", "beginn.map { stand.ab.istGleichzeitig($0) } ?? false", "logik", "Einen ersten Stand gibt es hier immer."),
    ("Umstellungen.swift", "links.offset > rechts.offset", "vergleich", "Zwei Plätze in der Liste sind nie gleich."),
    ("Umstellungen.swift", "umstellungen.first", ".last", "Es läuft nie mehr als eine zugleich: Jede endet spätestens, wenn die nächste beginnt."),
    ("Umstellungen.swift", "&& laeuft(umstellung, nach: beginn)", "zeile", "Eine, die schon zu Ende war, überschneidet sich mit nichts. Ob sie abgelöst wird, ist dann gleich."),
    ("Buchung.swift", "alt.gebucht.first(where:", ".last", "Jede Nummer steht höchstens einmal da, das prüft schon das Lesen."),
    ("ErsteHandlungen.swift", "tage.sorted { $0.datum < $1.datum }", "vergleich", "Kein Tag kommt doppelt vor, gleich gibt es nicht."),
    ("Form.swift", "if zurueck == daten {", "zeile", "Nur die Abkürzung. Ohne sie wird langsam verglichen, mit demselben Ergebnis."),
    ("Form.swift", "return gelesen", "zeile", "Dieselbe Abkürzung."),
]


# ---------------------------------------------------------------- Fehler ausdenken

def maske(zeile):
    """Dieselbe Zeile, aber Texte und Kommentare sind Leerzeichen. So bleibt jede Stelle, wo sie war."""
    aus, im_text, i = [], False, 0
    while i < len(zeile):
        z = zeile[i]
        if im_text:
            if z == "\\" and zeile[i + 1:i + 2] == "(":
                tiefe, j = 0, i + 1
                while j < len(zeile):
                    tiefe += {"(": 1, ")": -1}.get(zeile[j], 0)
                    j += 1
                    if tiefe == 0:
                        break
                aus.append(" " + zeile[i + 1:j])
                i = j
                continue
            if z == "\\":
                aus.append("  ")
                i += 2
                continue
            im_text = z != '"'
            aus.append(" ")
        elif z == '"':
            im_text = True
            aus.append(" ")
        elif zeile.startswith("//", i):
            aus.append(" " * (len(zeile) - i))
            break
        else:
            aus.append(z)
        i += 1
    return "".join(aus)


def zahlen(text):
    if re.fullmatch(r"0x[0-9A-Fa-f_]+", text):
        n = int(text.replace("_", ""), 16)
        return [hex(n + 1), hex(n - 1)]
    if re.fullmatch(r"[0-9][0-9_]*", text):
        n = int(text.replace("_", ""))
        return [str(n + 1)] + ([str(n - 1)] if n > 0 else [])
    x = float(text.replace("_", ""))
    return [repr(x * 2), repr(x / 2)]


TAUSCH = [
    ("vergleich", r"(?<= )<=(?= )", ["<", ">"]), ("vergleich", r"(?<= )>=(?= )", [">", "<"]),
    ("vergleich", r"(?<= )<(?= )", ["<=", ">="]), ("vergleich", r"(?<= )>(?= )", [">=", "<="]),
    ("vergleich", r"(?<= )==(?= )", ["!="]), ("vergleich", r"(?<= )!=(?= )", ["=="]),
    ("logik", r"&&", ["||"]), ("logik", r"\|\|", ["&&"]), ("logik", r"(?<![=\w)\]}])!(?=[\w(])", [""]),
    ("logik", r"\btrue\b", ["false"]), ("logik", r"\bfalse\b", ["true"]),
    ("logik", r"(?<= )\+(?= )", ["-"]), ("logik", r"(?<= )-(?= )", ["+"]), ("logik", r"(?<= )\+=(?= )", ["-="]), ("logik", r"(?<= )-=(?= )", ["+="]),
    ("logik", r"(?<=[ (])-(?=[\w.])", [""]), ("logik", r"(?<= )\*(?= )", ["/"]), ("logik", r"(?<= )/(?= )", ["*"]), ("logik", r"(?<= )%(?= )", ["/"]),
    ("logik", r"(?<= )\^(?= )", ["|"]), ("logik", r"&\*", ["&+"]),
    ("logik", r"\bmin\b", ["max"]), ("logik", r"\bmax\b", ["min"]), ("logik", r"\.first\b", [".last"]), ("logik", r"\.last\b", [".first"]),
    ("logik", r"\.prefix\b", [".suffix"]), ("logik", r"\.suffix\b", [".prefix"]), ("logik", r"\.dropFirst\b", [".dropLast"]),
    ("logik", r"\.\.\.(?=\w)", ["..<"]), ("logik", r"\.\.<", ["..."]), ("logik", r"\.reversed\(\)", [""]), ("logik", r"\.allSatisfy\b", [".contains"]),
    ("logik", r"\bdavor\b(?=\))", ["danach"]), ("logik", r"\bbreak\b", ["continue"]), ("logik", r"\bcontinue\b", ["break"]),
    ("zahl", r"(?<![\w.$#])(?:0x[0-9A-Fa-f_]+|\d[\d_]*(?:\.\d+)?(?:e\d+)?)(?![\w])", None),
]


def fehler_in(datei, quelle):
    zeilen = quelle.split("\n")
    masken = [maske(z) for z in zeilen]
    for nr, (zeile, m) in enumerate(zip(zeilen, masken)):
        if not m.strip() or m.strip().startswith(("import ", "@", "#", "///")):
            continue
        for art, muster, dafuer in TAUSCH:
            for treffer in re.finditer(muster, m):
                for neu in dafuer if dafuer is not None else zahlen(treffer.group()):
                    andere = zeile[:treffer.start()] + neu + zeile[treffer.end():]
                    yield {"datei": datei, "zeile": nr + 1, "art": art, "alt": zeile.strip(), "neu": andere.strip(),
                           "text": "\n".join(zeilen[:nr] + [andere] + zeilen[nr + 1:])}
        kern = m.strip()
        if re.fullmatch(r"[{}()\[\], ]*(else \{)?", kern) or kern.startswith(("} ", "init", "func ", "private func", "static func", "public func", "public init")):
            continue
        if kern.endswith("{"):
            if kern.startswith(("guard ", "if ", "for ", "while ")):
                tiefe, ende = 0, nr
                for j in range(nr, len(zeilen)):
                    tiefe += masken[j].count("{") - masken[j].count("}")
                    if tiefe == 0:
                        ende = j
                        break
                if ende > nr and masken[ende].strip() == "}":
                    yield {"datei": datei, "zeile": nr + 1, "art": "zeile", "alt": zeile.strip(), "neu": "(ganzer Block weg)",
                           "text": "\n".join(zeilen[:nr] + zeilen[ende + 1:])}
            continue
        yield {"datei": datei, "zeile": nr + 1, "art": "zeile", "alt": zeile.strip(), "neu": "(Zeile weg)",
               "text": "\n".join(zeilen[:nr] + zeilen[nr + 1:])}


def mehrzeilige_guards(datei, quelle):
    """Ein guard über mehrere Zeilen: der ganze Block einmal weg."""
    zeilen = quelle.split("\n")
    masken = [maske(z) for z in zeilen]
    for nr, m in enumerate(masken):
        if not m.strip().startswith("guard ") or m.rstrip().endswith("{"):
            continue
        tiefe, offen = 0, False
        for j in range(nr, len(zeilen)):
            tiefe += masken[j].count("{") - masken[j].count("}")
            offen = offen or masken[j].rstrip().endswith("else {")
            if offen and tiefe == 0:
                yield {"datei": datei, "zeile": nr + 1, "art": "zeile", "alt": zeilen[nr].strip(), "neu": "(ganzer Block weg)",
                       "text": "\n".join(zeilen[:nr] + zeilen[j + 1:])}
                break


# ---------------------------------------------------------------- bauen und prüfen

def rufe(befehl, ordner, zeit=600):
    try:
        e = subprocess.run(befehl, cwd=ordner, capture_output=True, text=True, errors="replace", timeout=zeit,
                           env={**os.environ, "KERN_KURZ": "1", "LD_LIBRARY_PATH": ordner})
        return e.returncode, e.stdout + e.stderr
    except subprocess.TimeoutExpired:
        return "haengt", ""


def kern_bauen(ordner):
    """Übersetzt nur, was sich geändert hat. Das geht viermal so schnell wie alles auf einmal."""
    quellen = sorted(os.path.relpath(os.path.join(w, d), ordner) for w, _, ds in os.walk(os.path.join(ordner, "Sources")) for d in ds if d.endswith(".swift"))
    plan = {"": {"swift-dependencies": "teile/alles.swiftdeps"}, **{q: {"object": f"teile/{os.path.basename(q)[:-6]}.o", "swift-dependencies": f"teile/{os.path.basename(q)[:-6]}.swiftdeps"} for q in quellen}}
    os.makedirs(os.path.join(ordner, "teile"), exist_ok=True)
    json.dump(plan, open(os.path.join(ordner, "plan.json"), "w"))
    return rufe(["swiftc", "-swift-version", "6", "-Onone", "-incremental", "-j", "1", "-emit-library", "-emit-module", "-enable-testing", "-suppress-warnings", "-module-name", "Kern",
                 "-output-file-map", "plan.json", *quellen, "-o", "libKern.so"], ordner)


def zuerst(datei):
    return next((tests for anfang, tests in ZUERST if datei.startswith(anfang)), "")


def hauptdatei(ordner):
    """XCTest auf Linux braucht eine Liste aller Tests."""
    klassen = []
    for name in sorted(d for d in os.listdir(os.path.join(ordner, "Tests", "KernTests")) if d.endswith(".swift")):
        text = open(os.path.join(ordner, "Tests", "KernTests", name), encoding="utf-8").read()
        for treffer in re.finditer(r"final class (\w+): XCTestCase \{", text):
            naechste = re.search(r"\nfinal class ", text[treffer.end():])
            koerper = text[treffer.end():treffer.end() + naechste.start()] if naechste else text[treffer.end():]
            tests = re.findall(r"\n    func (test\w+)\(\)", koerper)
            if treffer.group(1) != "VerbotenTests":      # sucht nur im Text der Quellen
                klassen.append((treffer.group(1), tests))
    # Die langen zuletzt.
    langsam = ["KernAblaufTests", "BeispieleDerBrueckeTests", "BuchhalterTests", "KernBeispieleTests", "FolgenTests", "WeckerTests"]
    klassen.sort(key=lambda k: langsam.index(k[0]) + 1 if k[0] in langsam else 0)
    teile = ",\n".join("    testCase([\n" + ",\n".join(f'        ("{t}", {k}.{t})' for t in ts) + "\n    ])" for k, ts in klassen)
    open(os.path.join(ordner, "main.swift"), "w", encoding="utf-8").write(SOFORT_ENDE + f"XCTMain([\n{teile}\n])\n")
    return sum(len(t) for _, t in klassen)


def kennzeichen():
    """Ändert sich eine Quelle oder ein Test, wird alles neu gebaut."""
    h = hashlib.sha256()
    for ordner in ("Sources", "Tests"):
        for w, unter, ds in os.walk(os.path.join(HIER, ordner)):
            unter.sort()
            for d in sorted(ds):
                h.update(d.encode() + open(os.path.join(w, d), "rb").read())
    return h.hexdigest()


def vorbereiten():
    global ZEIT_ALLE
    grund, zettel = os.path.join(BAU, "kern"), os.path.join(BAU, "gebaut.json")
    if os.path.exists(zettel):
        alt = json.load(open(zettel))
        if alt["kennzeichen"] == kennzeichen():
            ZEIT_ALLE = alt["zeit"]
            return grund
    shutil.rmtree(BAU, ignore_errors=True)
    os.makedirs(grund)
    shutil.copytree(os.path.join(HIER, "Sources"), os.path.join(grund, "Sources"))
    shutil.copytree(os.path.join(HIER, "Tests", "KernTests"), os.path.join(grund, "Tests", "KernTests"))
    beispiele = os.path.join(HIER, "..", "beispiele")
    if os.path.isdir(beispiele):
        shutil.rmtree(os.path.join(BAU, "beispiele"), ignore_errors=True)
        shutil.copytree(beispiele, os.path.join(BAU, "beispiele"))
    # Hier liegt alles in einem Modul, auch die Grundlage
    for d in os.listdir(os.path.join(grund, "Tests", "KernTests")):
        pfad = os.path.join(grund, "Tests", "KernTests", d)
        if d.endswith(".swift"):
            inhalt = open(pfad, encoding="utf-8").read()
            open(pfad, "w", encoding="utf-8").write(inhalt.replace("@testable import Grundlage\n", ""))
    anzahl = hauptdatei(grund)
    code, text = kern_bauen(grund)
    if code:
        sys.exit("Der Kern übersetzt nicht:\n" + text[-3000:])
    ordner = os.path.join(grund, "Tests", "KernTests")
    tests = sorted(os.path.join(ordner, d) for d in os.listdir(ordner) if d.endswith(".swift"))
    code, text = rufe(["swiftc", "-swift-version", "6", "-Onone", "-j", str(ARBEITER), "-suppress-warnings", "-module-name", "KernTests", "-I", grund, "-L", grund, "-lKern", "-lXCTest", *tests,
                       "main.swift", "-o", "pruefer"], grund)
    if code:
        sys.exit("Die Tests übersetzen nicht:\n" + text[-3000:])
    beginn = time.monotonic()
    code, text = rufe(["./pruefer"], grund, 900)
    if code:
        sys.exit("Schon ohne Fehler sind Tests rot:\n" + text[-3000:])
    ZEIT_ALLE = max(ZEITGRENZE, 4 * (time.monotonic() - beginn))
    json.dump({"kennzeichen": kennzeichen(), "zeit": ZEIT_ALLE}, open(zettel, "w"))
    print(f"Ohne Fehler: {anzahl} Tests grün in {time.monotonic() - beginn:.0f} Sekunden.", flush=True)
    return grund


def schluessel(f):
    return hashlib.sha256((f["datei"] + "\n" + f["text"]).encode()).hexdigest()


def bekannte():
    """Was in einem früheren Teil schon geprüft ist, solange Quellen und Tests dieselben sind."""
    class Bekannte(dict):
        offen = set()
    aus, heute = Bekannte(), TESTSTAND()
    if os.path.exists(MITSCHRIFT):
        for zeile in open(MITSCHRIFT, encoding="utf-8"):
            x = json.loads(zeile)
            if x["ergebnis"] != "UNBEMERKT" or x["tests"] == heute:
                aus[x["schluessel"]] = x
            else:
                aus.offen.add(x["schluessel"])
    return aus


def TESTSTAND():
    h = hashlib.sha256()
    ordner = os.path.join(HIER, "Tests", "KernTests")
    for d in sorted(os.listdir(ordner)):
        if d.endswith(".swift"):
            h.update(open(os.path.join(ordner, d), "rb").read())
    return h.hexdigest()


def entschuldigte():
    """Jeder unbemerkte Fehler, der als „bedeutet nichts“ gilt, mit seinem Grund. Zum Nachlesen."""
    wurzel, bekannt = os.path.join(HIER, "Sources", "Kern"), {}
    for zeile in open(MITSCHRIFT, encoding="utf-8"):
        x = json.loads(zeile)
        bekannt[x["schluessel"]] = x
    for w, _, ds in sorted(os.walk(wurzel)):
        for d in sorted(ds):
            name = os.path.relpath(os.path.join(w, d), wurzel)
            quelle = open(os.path.join(w, d), encoding="utf-8").read()
            for f in list(fehler_in(name, quelle)) + list(mehrzeilige_guards(name, quelle)):
                x = bekannt.get(schluessel(f))
                if f["alt"] != f["neu"] and x and x["ergebnis"] in ("UNBEMERKT", "bedeutet nichts") and grund_fuer(f):
                    print(f"{f['datei']}:{f['zeile']} [{f['art']}] {f['alt'].strip()}  ->  {f['neu'].strip()}\n      {grund_fuer(f)}")


def zusammen():
    """Zählt alle Teile zusammen. Nur Fehler, die es in den heutigen Quellen noch gibt."""
    wurzel, bekannt = os.path.join(HIER, "Sources", "Kern"), {}
    if os.path.exists(MITSCHRIFT):
        for zeile in open(MITSCHRIFT, encoding="utf-8"):
            x = json.loads(zeile)
            bekannt[x["schluessel"]] = x
    je_datei, offen, fehlt, zaehler = collections.defaultdict(collections.Counter), [], 0, collections.Counter()
    for w, _, ds in sorted(os.walk(wurzel)):
        for d in sorted(ds):
            name = os.path.relpath(os.path.join(w, d), wurzel)
            if name.endswith("Vertragstext.swift"):
                continue
            quelle = open(os.path.join(w, d), encoding="utf-8").read()
            for f in list(fehler_in(name, quelle)) + list(mehrzeilige_guards(name, quelle)):
                if f["alt"] == f["neu"]:
                    continue
                x = bekannt.get(schluessel(f))
                if x is None:
                    fehlt += 1
                    continue
                e = x["ergebnis"]
                if e == "UNBEMERKT" and grund_fuer(f):
                    e = "nur auf iOS" if grund_fuer(f).startswith("PC:") else "bedeutet nichts"
                elif e == "UNBEMERKT":
                    offen.append(f)
                zaehler[e] += 1
                je_datei[name][e] += 1
    for name in sorted(je_datei):
        print(f"  {name:38} {dict(je_datei[name])}")
    for f in offen:
        print(f"  UNBEMERKT {f['datei']}:{f['zeile']} [{f['art']}]\n      {f['alt']}\n      {f['neu']}")
    print(f"Zusammen: {sum(zaehler.values())} geprüft, {dict(zaehler)}, noch nicht geprüft {fehlt}")
    return 1 if offen or fehlt else 0


def pruefe(fehler, grund, plaetze, schluss=None):
    if schluss and time.monotonic() > schluss:
        return "keine Zeit", ""
    platz = plaetze.get()
    ordner = os.path.join(BAU, f"platz-{platz}")
    try:
        if not os.path.isdir(ordner):
            os.makedirs(ordner)
            shutil.copytree(os.path.join(grund, "Sources"), os.path.join(ordner, "Sources"))
        ziel = os.path.join(ordner, "Sources", "Kern", fehler["datei"])
        heil = open(ziel, encoding="utf-8").read()
        open(ziel, "w", encoding="utf-8").write(fehler["text"])
        try:
            code, _ = kern_bauen(ordner)
            if code:
                return "übersetzt nicht", ""
            code, text = 0, ""
            if zuerst(fehler["datei"]):
                code, text = rufe([os.path.join(grund, "pruefer"), ",".join("KernTests." + k for k in zuerst(fehler["datei"]).split(","))], ordner, ZEITGRENZE)
            if code == 0:
                code, text = rufe([os.path.join(grund, "pruefer")], ordner, ZEIT_ALLE)
        finally:
            open(ziel, "w", encoding="utf-8").write(heil)
        if code == 0:
            return "UNBEMERKT", ""
        if code == "haengt":
            return "hängt", ""
        rot = re.search(r"ROT (\S+)", text)
        return ("rot", rot.group(1)) if rot else ("stürzt ab", "")
    finally:
        plaetze.put(platz)


def grund_fuer(f):
    """Beginnt die Stelle mit „=“, muss es die ganze Zeile sein. Sonst entschuldigte ein kurzes Wort wie `return` auch echte Lücken."""
    zeile = f["alt"].strip()
    for datei, stelle, art, warum in GLEICH:
        passt = re.fullmatch(stelle[1:], zeile) if stelle.startswith("=") else stelle in f["alt"]
        if f["datei"].endswith(datei) and passt and (art is None or art == f["art"] or art in f["neu"]):
            return warum
    return None


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--datei", default="")
    a.add_argument("--offen", action="store_true")
    a.add_argument("--stichprobe", type=int, default=1)
    a.add_argument("--teil", default="1/1")
    a.add_argument("--minuten", type=float, default=0)
    a.add_argument("--zusammen", action="store_true")
    a.add_argument("--entschuldigt", action="store_true")
    a.add_argument("--liste", default="", help="Ausgaben früherer Läufe: nur, was dort einmal unbemerkt blieb")
    a.add_argument("--seit", default="", help="Kopie eines früheren Stands: nur Zeilen, die es dort noch nicht gab")
    a = a.parse_args()
    if a.entschuldigt:
        return entschuldigte()
    if a.zusammen:
        return zusammen()
    schluss = time.monotonic() + a.minuten * 60 if a.minuten else None
    grund = vorbereiten()
    alle = []
    wurzel = os.path.join(grund, "Sources", "Kern")
    for w, _, ds in sorted(os.walk(wurzel), reverse=True):
        for d in sorted(ds):
            name = os.path.relpath(os.path.join(w, d), wurzel)
            if name.endswith("Vertragstext.swift"):      # erzeugt, ein Test vergleicht ihn Zeichen für Zeichen mit bau/beispiele
                continue
            if any(teil in name for teil in a.datei.split(",")):
                quelle = open(os.path.join(w, d), encoding="utf-8").read()
                alle += list(fehler_in(name, quelle)) + list(mehrzeilige_guards(name, quelle))
    alle = [f for f in alle if f["alt"] != f["neu"]][::a.stichprobe]
    if a.liste:
        einmal = {(os.path.basename(d), alt, neu) for pfad in a.liste.split(",") for d, alt, neu in re.findall(r"UNBEMERKT (\S+?):\d+ \[\w+\]\n {6}(.*)\n {6}(.*)", open(pfad, encoding="utf-8").read())}
        alle = [f for f in alle if (os.path.basename(f["datei"]), f["alt"].strip(), f["neu"].strip()) in einmal]
    if a.seit:
        frueher = {}
        for w, _, ds in os.walk(a.seit):
            for d in ds:
                if d.endswith(".swift"):
                    frueher[d] = {z.strip().replace("public ", "") for z in open(os.path.join(w, d), encoding="utf-8")}
        alle = [f for f in alle if f["alt"].strip().replace("public ", "") not in frueher.get(os.path.basename(f["datei"]), set())]
    nr, von = (int(x) for x in a.teil.split("/"))
    alle = alle[nr - 1::von]
    fertig = bekannte()
    # Ein geklärter Fehler bleibt geklärt, auch wenn Tests dazukommen. Die anderen unbemerkten laufen dann noch einmal.
    alle = [f for f in alle if schluessel(f) not in fertig and not (schluessel(f) in fertig.offen and grund_fuer(f))]
    random.Random(1).shuffle(alle)      # So sieht man nach dem ersten Teil schon, wo überall etwas fehlt
    if a.offen:
        offen = {(o["datei"], o["alt"], o["neu"]) for o in json.load(open(STAND, encoding="utf-8"))}
        alle = [f for f in alle if (f["datei"], f["alt"], f["neu"]) in offen]
    print(f"{len(alle)} Fehler werden einzeln eingebaut.", flush=True)

    teststand, plaetze = TESTSTAND(), queue.Queue()
    for platz in range(ARBEITER):
        plaetze.put(platz)
    zaehler, je_datei, offen, gleich, finder = collections.Counter(), collections.defaultdict(collections.Counter), [], [], collections.Counter()
    with concurrent.futures.ThreadPoolExecutor(ARBEITER) as pool:
        laeufe = {pool.submit(pruefe, f, grund, plaetze, schluss): f for f in alle}
        for i, lauf in enumerate(concurrent.futures.as_completed(laeufe), 1):
            f = laeufe[lauf]
            ergebnis, test = lauf.result()
            if ergebnis != "keine Zeit":
                with open(MITSCHRIFT, "a", encoding="utf-8") as mit:
                    mit.write(json.dumps({"schluessel": schluessel(f), "ergebnis": ergebnis, "test": test, "tests": teststand}) + "\n")
            if ergebnis == "UNBEMERKT" and grund_fuer(f):
                ergebnis = "nur auf iOS" if grund_fuer(f).startswith("PC:") else "bedeutet nichts"
                gleich.append(f)
            elif ergebnis == "UNBEMERKT":
                offen.append(f)
                print(f"  UNBEMERKT {f['datei']}:{f['zeile']} [{f['art']}]\n      {f['alt']}\n      {f['neu']}", flush=True)
            zaehler[ergebnis] += 1
            je_datei[f["datei"]][ergebnis] += 1
            finder[test] += 1
            if i % 100 == 0:
                print(f"  … {i} von {len(alle)}: {dict(zaehler)}", flush=True)
    if not a.datei and a.stichprobe == 1 or a.offen:
        json.dump([{k: f[k] for k in ("datei", "alt", "neu")} for f in offen], open(STAND, "w", encoding="utf-8"), ensure_ascii=False)

    print("\nJe Datei:")
    for name in sorted(je_datei):
        print(f"  {name:34} {dict(je_datei[name])}")
    gezaehlt = sum(v for k, v in zaehler.items() if k != "übersetzt nicht")
    bemerkt = zaehler["rot"] + zaehler["stürzt ab"] + zaehler["hängt"]
    print(f"\n{len(alle)} Fehler eingebaut, {zaehler['übersetzt nicht']} davon übersetzt der Compiler nicht.")
    print(f"Von {gezaehlt} übrigen: {bemerkt} bemerkt ({zaehler['rot']} rot, {zaehler['stürzt ab']} Absturz, {zaehler['hängt']} hängt), "
          f"{zaehler['bedeutet nichts']} bedeuten nichts, {zaehler['nur auf iOS']} am PC nicht prüfbar, {zaehler['UNBEMERKT']} UNBEMERKT.")
    if gleich:
        print("\nDiese bedeuten nichts oder sind am PC nicht prüfbar:")
        for f in sorted(gleich, key=lambda f: (f["datei"], f["zeile"])):
            print(f"  {f['datei']}:{f['zeile']}  {f['alt']}  ->  {f['neu']}\n      {grund_fuer(f)}")
    return 1 if offen else 0


if __name__ == "__main__":
    sys.exit(main())
