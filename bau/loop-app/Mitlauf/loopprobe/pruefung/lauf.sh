#!/bin/bash
# In Ubuntu: aufbauen und uebersetzen oder testen. Aufruf: lauf.sh <build-src> <rechnung> <kern> build|test [weitere Angaben an swift]
set -u
ziel=/root/loop1-bau
mkdir -p "$ziel"
python3 "$2/pruefung/aufbauen.py" "$1" "$2" "$3" "$ziel" || exit 1
cd "$ziel" && shift 3
nice -n 19 swift "$@" 2>&1
