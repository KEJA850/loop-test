#!/bin/bash
# Prüfung 10: Loops echter Rechenteil (LoopKit, LoopCore, LoopDataManager mit unseren Patches 01, 02 und 04) unter Linux. Nachgemacht sind nur Apples Bausteine (loopprobe/pruefung/ersatz).
# Aufruf im Arbeitsordner: loopprobe.sh <Bauordner>. Braucht swift, python3, git und rsync. Ausgang 0 = alles grün
set -uo pipefail
bau="${1:?Bauordner angeben}"; py="${PYTHON:-python3}"; probe=Mitlauf/loopprobe; ws="$(pwd)"; gut=0
for p in swift "$py" git rsync; do command -v "$p" > /dev/null || { echo "::error::$p fehlt, Loops Rechnung ist nicht geprüft"; exit 1; }; done
[ -s $probe/dateien.txt ] || { echo "::error::$probe/dateien.txt fehlt, Loops Rechnung ist nicht geprüft"; exit 1; }
# aufbauen.py erwartet Loop im Original und unsere Dateien so, wie sie auf Kevins PC im Ordner bau liegen. Loop ist hier schon gepatcht, darum kommt es frisch aus git
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; unser="$tmp/bau/loop/rechnung"; mkdir -p "$tmp/loops" "$unser"
for m in Loop LoopKit; do mkdir "$tmp/loops/$m"; git -C "$m" archive HEAD | tar -x -C "$tmp/loops/$m" || { echo "::error::Loops Original von $m ist nicht zu bekommen"; exit 1; }; done
while read -r teil d; do [ -f "$d" ] || { echo "::error::$d fehlt, steht aber in $probe/dateien.txt"; exit 1; }; mkdir -p "$tmp/bau/$teil/$(dirname "$d")"; cp "$d" "$tmp/bau/$teil/$d"; done < $probe/dateien.txt
cp -r $probe/pruefung "$unser/"; cp -r Mitlauf/bau/kern "$tmp/bau/"; mkdir -p "$bau"
"$py" "$unser/pruefung/aufbauen.py" "$tmp/loops" "$unser" "$tmp/bau/kern" "$bau" || { echo "::error::Loops Rechnung ließ sich nicht aufbauen"; exit 1; }
cd "$bau" || exit 1
swift build --build-tests > bauen.log 2>&1 || { grep -aE 'error:' bauen.log | sort -u | head -40; tail -3 bauen.log; echo "::error::Loops Rechnung lässt sich mit unseren Dateien nicht übersetzen"; exit 1; }
# Unsere Tests: alle grün, und nichts übersprungen, außer am Mac (SperrenTests), gleich danach mit einer Datei (VergleichTests, testFuerDenPC) und von Hand als root (testWirklichVoll, pruefung/volle_platte.sh)
swift test --skip-build --filter '^LoopTests\.' > unsere.log 2>&1 || { grep -aE 'error:|failed' unsere.log | sort -u | head -30; echo "::error::Unsere Tests an Loops Rechnung sind rot"; gut=1; }
grep -aE "^Test Case '.*' skipped" unsere.log | grep -avE "'(SperrenTests\.|VergleichTests\.|MitschriftTests\.testFuerDenPC'|MitschriftTests\.testWirklichVoll')" && { echo "::error::Tests an Loops Rechnung wurden übersprungen"; gut=1; }
n=$(grep -aE "^Test Case '.*' passed" unsere.log | grep -acvE "'(SperrenTests|VergleichTests)\."); soll=$(sed '1,/^# Unsere eigenen Tests/d' "$ws/Mitlauf/erwartet-test.txt" | awk '$1 == "muss" && $2 != "SperrenTests" && $2 != "VergleichTests" { s += $3 } END { print s + 0 }'); soll=$((soll - $(grep -acE "^Test Case 'MitschriftTests\.(testFuerDenPC|testWirklichVoll)' skipped" unsere.log)))
[ "$n" = "$soll" ] && [ "$n" -gt 0 ] || { echo "::error::$n unserer Tests an Loops Rechnung sind grün gelaufen, verlangt sind $soll (erwartet-test.txt)"; gut=1; }
# Loops eigene Tests: Diese fünf scheitern unter Linux, vier in der letzten Kommastelle, einer am alten Walsh-Modell, das die App nicht benutzt (bau/loop/rechnung/STAND.md). Jeder andere ist rot, und wird einer davon grün, stimmt die Liste nicht mehr
swift test --skip-build --filter '^LoopKitTests\.' > loops.log 2>&1
ist=$(grep -aoE "^Test Case '[^']+' failed" loops.log | cut -d"'" -f2 | sort | tr '\n' ' '); erwartet=$(grep -av '^#' "$ws/$probe/scheitern-unter-linux.txt" | sort | tr '\n' ' '); m=$(grep -acE "^Test Case '.*' (passed|failed)" loops.log)
[ "$m" -gt 100 ] || { tail -5 loops.log; echo "::error::Von Loops eigenen Tests zur Rechnung liefen nur $m"; gut=1; }
[ "$ist" = "$erwartet" ] || { echo "::error::Von Loops eigenen Tests scheitern unter Linux: ${ist:-keine }. Erwartet: $erwartet"; gut=1; }
# Dieselben zufälligen Lagen mit Loop und mit dem Programm am PC gerechnet (T18)
rm -f lagen.txt; LOOP_VERGLEICH="$bau/lagen.txt" LOOP_SAAT=1 LOOP_ANZAHL=200 swift test --skip-build --filter VergleichTests > vergleich.log 2>&1 || { tail -5 vergleich.log; echo "::error::Die Lagen für den Vergleich ließen sich nicht rechnen"; gut=1; }
if [ -s lagen.txt ]; then aus=$("$py" "$unser/pruefung/vergleiche.py" lagen.txt "$ws/Mitlauf/pc" 2>&1) || { echo "::error::Loop und das Programm am PC rechnen verschieden"; gut=1; }; echo "$aus" | tail -3; else echo "::error::Der Vergleich mit dem Programm am PC fehlt"; gut=1; fi
# Dasselbe für Loops Durchgänge: durch Loops Speicher, unsere Tagesdateien und den Kern bis in die Datendatei, gelesen vom Programm am PC (T10)
if grep -aqrs LOOP_DURCHGAENGE "$ws/Mitlauf/Tests/Test"; then
  rm -rf durchgaenge; mkdir durchgaenge
  LOOP_DURCHGAENGE="$bau/durchgaenge" swift test --skip-build --filter MitschriftTests/testFuerDenPC > durchgaenge.log 2>&1 && aus=$("$py" "$unser/pruefung/durchgaenge_vergleichen.py" durchgaenge "$ws/Mitlauf/pc" 2>&1) || { tail -5 durchgaenge.log; echo "::error::Loops Durchgänge kommen am PC nicht richtig an"; gut=1; }
  echo "$aus" | tail -2
fi
[ $gut -ne 0 ] || echo "Loops Rechnung: $n eigene Tests grün, von Loops $m Tests scheitern nur die $(echo "$erwartet" | wc -w) bekannten"
exit $gut
