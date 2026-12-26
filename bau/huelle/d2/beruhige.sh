#!/bin/bash
# Wartet, bis der Simulator nach dem Start mit sich selbst fertig ist. Sonst dauern die Tests ein Vielfaches und scheitern an Zeitgrenzen.
# Aufruf: beruhige.sh <Kennung des Simulators>. Das Warten selbst macht bau/loop-app/Mitlauf/simulator.py.
# Daran scheitert nie ein Lauf: Fehlt das Skript oder kennt es „beruhigen“ noch nicht, gibt es eine Warnung, und die Tests beginnen wie frueher.
skript="${SIMULATOR_PY:-$(cd "$(dirname "$0")/../.." && pwd)/loop-app/Mitlauf/simulator.py}"
if [ ! -f "$skript" ]; then
  echo "::warning::simulator.py fehlt noch im Projekt. Die Tests beginnen, ohne auf einen ruhigen Mac zu warten"
elif ! grep -q "beruhigen" "$skript"; then
  echo "::warning::simulator.py kennt „beruhigen“ noch nicht. Die Tests beginnen, ohne auf einen ruhigen Mac zu warten"
elif ! python3 "$skript" beruhigen "$1"; then
  echo "::warning::simulator.py ist gescheitert. Die Tests beginnen trotzdem"
fi
exit 0
