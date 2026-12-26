#!/bin/bash
# Zwischenstück für Kevins PC: In Git Bash gibt es kein Swift, in Ubuntu schon. Führt denselben Befehl dort aus, im selben Ordner.
# Aufruf: swift_ubuntu.sh swift|swiftc|bash <Angaben …>, bash nur für loopprobe.sh, macht vorpruefung.sh von selbst. Hier steht keine Regel, nur Wege und Rückgabewert.
#   Wege von Windows (C:/… oder /tmp/…) heißen in Ubuntu /mnt/c/…   Der Bauordner hinter --scratch-path liegt schon in Ubuntu und bleibt, wie er ist.
#   Grün ist es nur, wenn Ubuntu am Schluss selbst sagt, wie es ausging. Startet es nicht oder bricht es ab, fehlt diese Zeile, und es ist rot, egal was wsl.exe meldet.
set -uo pipefail
ubuntu="${UBUNTU:-Ubuntu-24.04}"
dort() {   # ein Weg, wie er in Ubuntu heißt
  local w; w=$(cygpath -ml "$1") || return 1
  case "$w" in
    [A-Za-z]:/*) printf '/mnt/%s%s' "$(printf %s "${w%%:*}" | tr '[:upper:]' '[:lower:]')" "${w#*:}" ;;
    *) echo "::error::$1 liegt nicht auf einer Festplatte von Windows, Ubuntu findet es nicht" >&2; return 1 ;;
  esac
}
hier=$(dort "$PWD") || exit 1
programm="$1"; befehl="nice -n 19 $1"; shift; davor=""
# Bei bash (loopprobe.sh) steht der Bauordner ohne Namen davor da, dort wird nichts umgerechnet
for a in "$@"; do
  if [ "$davor" != --scratch-path ] && [ "$programm" != bash ]; then case "$a" in /*|[A-Za-z]:[/\\]*) a=$(dort "$a") || exit 1 ;; esac; fi
  befehl+=" $(printf %q "$a")"; davor="$a"
done
if [ -n "${PRUEFDATEI:-}" ]; then ziel=$(dort "$PRUEFDATEI") || exit 1; befehl="PRUEFDATEI=$(printf %q "$ziel") $befehl"; fi      # dorthin schreibt der Test aus T26 seine Datendatei
aus=$(mktemp); trap 'rm -f "$aus"' EXIT
printf 'cd %q && %s < /dev/null 2>&1\nprintf "\\nUBUNTU-ENDE %%s\\n" $?\n' "$hier" "$befehl" | WSL_UTF8=1 MSYS_NO_PATHCONV=1 wsl.exe -d "$ubuntu" -- bash -s > "$aus" 2>&1; wsl=$?
ende=$(grep -a '^UBUNTU-ENDE [0-9]*' "$aus" | tail -1 | tr -d '\r'); grep -av '^UBUNTU-ENDE ' "$aus" | sed '${/^$/d}' >&2
[ -n "$ende" ] || { echo "::error::$ubuntu hat nicht bis zum Ende geantwortet (wsl.exe: $wsl). Swift lief also nicht oder nicht ganz" >&2; exit 1; }
exit "${ende##* }"
