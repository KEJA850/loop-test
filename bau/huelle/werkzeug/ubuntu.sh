#!/bin/bash
# Baut und prueft die Huelle in Ubuntu. Aufruf in Git Bash:
#   MSYS_NO_PATHCONV=1 wsl.exe -d Ubuntu-24.04 -- bash "<Ordner bau in /mnt/c>/huelle/werkzeug/ubuntu.sh" [test|bauen] [Filter]
# Kopiert zuerst nach /root/huelle-bau, dort geht es viel schneller als auf /mnt/c.
set -euo pipefail
bau="$(cd "$(dirname "$0")/../.." && pwd)"
ziel="${HUELLE_BAU:-/root/huelle-bau}"
mkdir -p "$ziel"
rsync -a --delete --exclude .build "$bau/huelle/" "$ziel/huelle/"
rsync -a --delete --exclude .build "$bau/kern/" "$ziel/kern/"
rsync -a --delete "$bau/seite/app/" "$ziel/seite-app/"
rsync -a --delete "$bau/beispiele/" "$ziel/beispiele/"
cd "$ziel/huelle"
export PRUEFBAU="${PRUEFBAU:-1}" SEITE_APP="$ziel/seite-app" BEISPIELE="$ziel/beispiele"
ordner=".build-$PRUEFBAU"
case "${1:-test}" in
  bauen) nice -n 19 swift build --scratch-path "../$ordner" -j 8 2>&1 | tail -${ZEILEN:-60} ;;
  test) nice -n 19 swift test --scratch-path "../$ordner" -j 8 ${2:+--filter "$2"} 2>&1 | tail -${ZEILEN:-60} ;;
esac
