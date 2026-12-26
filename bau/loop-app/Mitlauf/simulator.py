"""Damit der Mac beim Testen ruhig ist, und damit wir sehen, ob er es war. Es prüft nichts und lockert nichts.
  simulator.py starten            Startet das iPhone im Simulator, bevor die Tests beginnen, und wartet, bis es fertig ist und der Mac zur Ruhe kommt
  simulator.py beruhigen <Gerät>  Dasselbe für einen Simulator, der schon gestartet ist: Störer abschalten, dann auf Ruhe warten. Gehört direkt vor die Tests, nach dem Übersetzen
  simulator.py messen <Datei>     Schreibt alle 10 Sekunden auf, wie ausgelastet der Mac ist, bis es beendet wird
  simulator.py auswerten <Datei>  Sagt es in wenigen Zeilen
Warum: Loops Tests warten je nach Stelle nur 1,5 oder 10 Sekunden. Fährt das iPhone daneben noch hoch, reicht das manchmal nicht (Läufe 51918994861, 51923143366, 51923157820).
Klappt beim Starten etwas nicht, gibt es eine Warnung, und xcodebuild startet den Simulator selbst wie früher. ZIEL in GITHUB_ENV sagt den Tests, welches Gerät es ist.
Ruhig heißt: Zweimal hintereinander ist mindestens die Hälfte der Rechenzeit frei. Der Lastwert taugt dafür nicht, der war im Lauf 51928723189 auch bei schnellen, grünen Tests um die 70. RUHE: so viele Sekunden wartet es höchstens.
Geholfen hat es (Lauf 51928723189): Alle Tests zusammen brauchten 97 Sekunden, in den zwölf Läufen davor 255 bis 597."""
import json
import os
import re
import subprocess
import sys
import time

NAME = "iPhone 17"
# Dienste von Apple, die im Simulator ständig abstürzen und neu starten (Lauf 51908959289: zehnmal). Loop benutzt sie nicht. Abgeschaltet werden sie nur in diesem Simulator
STOERER = ("intelligencetasksd",)


def simctl(*was, zeit=120):
    return subprocess.run(["xcrun", "simctl", *was], capture_output=True, text=True, timeout=zeit)


def stoerer(geraet):
    """Namen der Störer, wie launchctl im Simulator sie nennt"""
    return [z.split()[-1] for z in simctl("spawn", geraet, "launchctl", "list").stdout.splitlines() if z.split() and any(s in z.split()[-1] for s in STOERER)]


def abschalten(geraet):
    for dienst in stoerer(geraet):
        simctl("spawn", geraet, "launchctl", "remove", dienst)
        print(f"{dienst} im Simulator {'ließ sich nicht abschalten' if dienst in stoerer(geraet) else 'abgeschaltet'}")


def frei():
    """Wie viel Prozent der Rechenzeit am Mac gerade frei sind, über eine Sekunde gemessen. None, wenn top es nicht sagt"""
    werte = re.findall(r"CPU usage:.*?([\d.]+)% idle", frage("top", "-l", "2", "-s", "1", "-n", "0"))
    return float(werte[-1]) if werte else None      # die erste Angabe von top gilt seit dem Einschalten und sagt nichts


def warten():
    anfang, hoechstens, kerne, ruhig, naechste = time.time(), int(os.environ.get("RUHE", "720")), os.cpu_count() or 1, 0, 0
    while True:
        f, last, vorbei = frei(), os.getloadavg()[0], time.time() - anfang
        ruhig = ruhig + 1 if (f >= 50 if f is not None else last <= kerne) else 0
        if vorbei >= naechste or ruhig == 2:
            print(f"nach {vorbei:3.0f} Sekunden: {'unbekannt, wie viel' if f is None else f'{f:.0f} %'} frei, Last {last:.1f} bei {kerne} Kernen", flush=True)
            naechste += 60
        if ruhig == 2:
            print("Der Mac ist ruhig")
            return
        if vorbei >= hoechstens:
            print("Der Mac ist noch nicht ruhig, die Tests beginnen trotzdem")
            return
        time.sleep(float(os.environ.get("ABSTAND_MESSEN", "10")))


def beruhigen(geraet):
    try:
        abschalten(geraet)
    except Exception as f:
        print(f"::warning::Im Simulator ließ sich nichts abschalten ({f}). Die Tests laufen trotzdem")
    warten()


def starten():
    ziel = f"platform=iOS Simulator,name={NAME}"
    try:
        alle = json.loads(simctl("list", "devices", "available", "-j").stdout)["devices"]
        # Der Schlüssel heißt com.apple.CoreSimulator.SimRuntime.iOS-27-0. Es zählt das neueste iOS, so wählt auch xcodebuild
        passend = [([int(z) for z in m[1].split("-")], g["udid"]) for k, geraete in alle.items() if (m := re.search(r"\.iOS-([\d-]+)$", k)) for g in geraete if g["name"] == NAME]
        if not passend:
            raise RuntimeError(f"es gibt kein {NAME}")
        fassung, geraet = max(passend)
        simctl("boot", geraet)      # läuft es schon, sagt simctl das als Fehler. Ob es wirklich da ist, sagt die nächste Zeile
        r = simctl("bootstatus", geraet, "-b", zeit=600)
        if r.returncode:
            raise RuntimeError(f"es wurde nicht fertig: {(r.stderr or r.stdout).strip()[-200:]}")
        ziel = f"platform=iOS Simulator,id={geraet}"
        print(f"Simulator bereit: {NAME} mit iOS {'.'.join(map(str, fassung))}")
        abschalten(geraet)
    except Exception as f:      # was auch immer es ist: Am Vorbereiten soll kein Testlauf scheitern
        print(f"::warning::Beim Vorbereiten des Simulators ging etwas nicht ({f}). Die Tests laufen trotzdem")
    warten()
    if os.environ.get("GITHUB_ENV"):
        with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as f:
            f.write(f"ZIEL={ziel}\n")
    print(f"Getestet wird auf: {ziel}")


def frage(*was):
    try:
        return subprocess.run(was, capture_output=True, text=True, timeout=20).stdout
    except (OSError, subprocess.TimeoutExpired):
        return ""


def messen(datei):
    with open(datei, "w", encoding="utf-8") as f:
        for _ in range(int(os.environ.get("MESSUNGEN", "900"))):      # höchstens zweieinhalb Stunden, falls es niemand beendet
            m = re.search(r"used = ([\d.,]+)M", frage("sysctl", "-n", "vm.swapusage"))
            faul = [z.split(None, 1) for z in frage("ps", "-Aro", "pcpu=,comm=").splitlines()[:3]]
            wer = ", ".join(f"{z[1].split('/')[-1]} {z[0]} %" for z in faul if len(z) == 2)
            f.write(json.dumps({"uhr": time.strftime("%H:%M:%S", time.gmtime()), "last": os.getloadavg()[0], "frei": frei(), "ausgelagert": float(m[1].replace(",", ".")) if m else None, "wer": wer}) + "\n")
            f.flush()
            time.sleep(float(os.environ.get("ABSTAND_MESSEN", "10")))


def auswerten(datei):
    try:
        werte = [json.loads(z) for z in open(datei, encoding="utf-8") if z.endswith("}\n")]
    except OSError:
        werte = []
    if not werte:
        print("Auslastung am Mac: nicht gemessen")
        return
    lasten, kerne = [w["last"] for w in werte], os.cpu_count() or 1
    top = max(werte, key=lambda w: w["last"])
    print(f"Auslastung am Mac mit {kerne} Kernen: vor den Tests {lasten[0]:.1f}, während der Tests im Mittel {sum(lasten) / len(lasten):.1f}, höchstens {top['last']:.1f} um {top['uhr']} UTC, über {2 * kerne} in {sum(x > 2 * kerne for x in lasten)} von {len(lasten)} Messungen")
    freie = [w["frei"] for w in werte if w.get("frei") is not None]
    if freie:
        print(f"Freie Rechenzeit während der Tests: im Mittel {sum(freie) / len(freie):.0f} %, wenigstens {min(freie):.0f} %, unter 10 % in {sum(x < 10 for x in freie)} von {len(freie)} Messungen")
    if top["wer"]:
        print(f"Am meisten rechneten da: {top['wer']}")
    speicher = [w["ausgelagert"] for w in werte if w["ausgelagert"] is not None]
    if speicher:
        print(f"Aus dem Speicher ausgelagert: am Anfang {speicher[0]:.0f} MB, höchstens {max(speicher):.0f} MB")


if __name__ == "__main__":
    was = sys.argv[1:]
    if was == ["starten"]:
        starten()
    elif len(was) == 2 and was[0] in ("beruhigen", "messen", "auswerten"):
        {"beruhigen": beruhigen, "messen": messen, "auswerten": auswerten}[was[0]](was[1])
    else:
        sys.exit(__doc__)
