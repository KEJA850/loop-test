#!/bin/bash
# Prueft d2/teste.sh mit einem gespielten xcodebuild: Was wird wiederholt, und was bleibt rot? Dazu d2/beruhige.sh. Laeuft in Ubuntu.
set -uo pipefail
teste="$(cd "$(dirname "$0")/../d2" && pwd)/teste.sh"
ort="$(mktemp -d)"; cd "$ort" || exit 1; mkdir bin
cat > bin/xcodebuild <<'X'
#!/bin/bash
lauf=$(( $(cat zaehler 2>/dev/null || echo 0) + 1 )); echo $lauf > zaehler; echo "$*" >> aufrufe
start="Application 'test.mitlauf.klein' does not have a process ID"
IFS=, read -ra rote <<< "$(sed -n "${lauf}p" plan)"; ende=0
for r in "${rote[@]}"; do
  [ "$r" = gut ] && continue
  ende=65; f="XCTAssertEqual failed"; [ "${r#start-}" != "$r" ] && f="$start"
  echo "/x/a.swift:51: error: -[Ziel.D2Tests ${r#start-}] : $f"; echo "Test Case '-[Ziel.D2Tests ${r#start-}]' failed (1.0 seconds)."
done
exit $ende
X
chmod +x bin/xcodebuild; export PATH="$ort/bin:$PATH"; schlecht=0
fall() { # <Titel> <Plan je Lauf> <Ausgang> <Laeufe>
  rm -f zaehler aufrufe x*; printf "$2\n" > plan
  bash "$teste" x KENNUNG D2Tests > ausgabe 2>&1; local a=$?
  if [ "$a $(cat zaehler)" = "$3 $4" ]; then echo "gut  $1"; else echo "ROT  $1: Ausgang $a, Laeufe $(cat zaehler)"; cat ausgabe; schlecht=1; fi
}
fall "alles gut" "gut" 0 1
fall "nur nicht gestartet, danach gut" "start-a\ngut" 0 2
grep -q -- "-only-testing:LoopTestKleinUITests/D2Tests/a " <(tail -1 aufrufe) && ! grep -q "D2Tests/b" aufrufe && [ -e x.log ] && [ -e x-nochmal.log ] || { echo "ROT  falsche Auswahl"; schlecht=1; }
fall "zweimal nicht gestartet bleibt rot" "start-a\nstart-a\ngut" 1 2
fall "beim zweiten Mal ein anderer Fehler" "start-a\na" 1 2
fall "ein anderer Fehler wird nie wiederholt" "a\ngut" 1 1
fall "beides: der andere bleibt rot" "start-a,b\ngut" 1 2
ruhe() { # <Titel> <simulator.py> <steht in der Ausgabe>
  SIMULATOR_PY="$2" bash "$(dirname "$teste")/beruhige.sh" KENNUNG > ausgabe 2>&1; local a=$?
  if [ "$a" = 0 ] && grep -q "$3" ausgabe; then echo "gut  $1"; else echo "ROT  $1: Ausgang $a"; cat ausgabe; schlecht=1; fi
}
echo 'import sys; assert sys.argv[1:] == ["beruhigen", "KENNUNG"]; print("Der Mac ist ruhig")' > neu.py
echo 'import sys; sys.exit("Aufruf: starten")' > alt.py
echo 'import sys; sys.exit("kaputt")  # beruhigen' > kaputt.py
ruhe "beruhigen: laeuft mit der richtigen Kennung" neu.py "^Der Mac ist ruhig"
grep -q "::warning::" ausgabe && { echo "ROT  Warnung ohne Grund"; schlecht=1; }
ruhe "beruhigen: Skript fehlt" gibtesnicht.py "::warning::simulator.py fehlt"
ruhe "beruhigen: Skript ist zu alt" alt.py "::warning::simulator.py kennt"
ruhe "beruhigen: Skript scheitert" kaputt.py "::warning::simulator.py ist gescheitert"
cd /; rm -rf "$ort"; exit $schlecht
