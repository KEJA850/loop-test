#!/bin/bash
# Eine Testklasse im Simulator, das Protokoll nach <Name>.log. Aufruf: teste.sh <Name> <Kennung des Simulators> <Testklasse>
# Konnte XCTest die App nicht starten, laeuft genau dieser Test einmal neu (nochmal.py). Jeder andere Fehler bleibt rot, ohne zweiten Versuch.
set -uo pipefail
hier="$(cd "$(dirname "$0")" && pwd)"
name="$1"; geraet="$2"; klasse="$3"

laufe() {
  local protokoll="$1"; shift
  xcodebuild -project "$hier/LoopTestKlein.xcodeproj" -scheme LoopTestKlein -destination "id=$geraet" -derivedDataPath bauordner -resultBundlePath "$protokoll.xcresult" "$@" test-without-building 2>&1 | tee "$protokoll.log" | grep -E "error:|Test Case|D2-|TEST|Executed"
  return "${PIPESTATUS[0]}"
}

laufe "$name" "-only-testing:LoopTestKleinUITests/$klasse" && exit 0
tests="$(python3 "$hier/nochmal.py" "$name.log")"; nurdas=$?
[ -n "$tests" ] || exit 1
auswahl=()
while IFS= read -r test; do
  echo "D2-WIEDERHOLT $test: XCTest konnte die App nicht starten" | tee -a "$name-nochmal.txt"
  auswahl+=("-only-testing:LoopTestKleinUITests/$test")
done <<< "$tests"
laufe "$name-nochmal" "${auswahl[@]}" || exit 1
# Gruen nur, wenn sonst nichts rot war
[ "$nurdas" -eq 0 ]
