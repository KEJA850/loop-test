"""Schiesst ein Programm, das ohne Pause bucht, immer wieder mittendrin ab (SIGKILL) und zählt danach nach.

Aufruf in Ubuntu:  taskset -c 0-3 nice -n 19 python3 -B absturz.py [Anzahl, sonst 300]

Anders als die Tests im Paket läuft das auf einer wirklichen Platte und mit einem wirklichen Ende des Programms.
Nach jedem Abschuss muss gelten: Alles Bestätigte ist genau einmal da, in der richtigen Reihenfolge, und höchstens
der eine Auftrag dazu, dessen Antwort noch ausstand. Kommt genau dieser noch einmal, ist er danach genau einmal da.
"""
import collections
import os
import random
import shutil
import signal
import subprocess
import sys
import time

HIER = os.path.dirname(os.path.abspath(__file__))
BAU = "/root/kern-bau/absturz"


def main():
    anzahl = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    shutil.rmtree(BAU, ignore_errors=True)
    os.makedirs(BAU)
    quellen = sorted(os.path.join(w, d) for w, _, ds in os.walk(os.path.join(HIER, "Sources")) for d in ds if d.endswith(".swift"))
    subprocess.run(["swiftc", "-swift-version", "6", "-O", "-wmo", "-j", "2", "-suppress-warnings", *quellen, os.path.join(HIER, "absturz", "main.swift"),
                    "-o", os.path.join(BAU, "buchen")], check=True)
    ordner, zufall = os.path.join(BAU, "daten"), random.Random(28032027)
    bestaetigt, offen, zaehler = [], None, collections.Counter()
    for runde in range(anzahl + 1):
        p = subprocess.Popen([os.path.join(BAU, "buchen"), ordner] + ([offen[1]] if offen else []), stdout=subprocess.PIPE, text=True)
        erste = p.stdout.readline().split()
        assert erste[:1] == ["DA"], f"Runde {runde}: {erste}"
        da = erste[1:]
        if offen and da == bestaetigt + [offen[0]]:
            zaehler["offener Auftrag war schon gebucht"] += 1
        else:
            assert da == bestaetigt, f"Runde {runde}: {len(da)} da, {len(bestaetigt)} bestätigt"
            zaehler["offener Auftrag war nicht gebucht"] += offen is not None
        if offen:
            nochmal = p.stdout.readline().split()
            assert nochmal == ["NOCHMAL", "true", "true" if len(da) > len(bestaetigt) else "false", offen[0]], nochmal
            bestaetigt.append(offen[0])
            offen = None
        if runde == anzahl:
            p.kill()
            break
        ende = time.monotonic() + zufall.uniform(0.001, 0.06)
        while time.monotonic() < ende:
            pass
        p.send_signal(signal.SIGKILL)
        for zeile in p.stdout.read().split("\n")[:]:
            wort, _, rest = zeile.partition(" ")
            if wort == "SENDE" and rest.endswith("}}"):
                offen = (rest.split('"nummer":"')[1][:36], rest)
            elif wort == "OK" and len(rest) == 36:
                bestaetigt.append(rest)
                offen = None
            elif wort in ("ABGELEHNT", "MELDUNG", "UNLESBAR"):
                sys.exit(f"Runde {runde}: {zeile}")
        p.wait()
        reste = [d for d in os.listdir(ordner) if d.endswith(".neu")]
        zaehler["mitten im Schreiben getroffen"] += bool(reste)
    dateien = sorted(os.listdir(ordner))
    assert not [d for d in dateien if "kaputt" in d], dateien
    print(f"{anzahl}-mal abgeschossen, {len(bestaetigt)} Buchungen, keine verloren, keine doppelt.")
    for was, zahl in sorted(zaehler.items()):
        print(f"  {was}: {zahl}")
    print("  Dateien am Ende:", ", ".join(dateien))


if __name__ == "__main__":
    main()
