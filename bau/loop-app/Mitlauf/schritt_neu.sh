#!/bin/bash
# Tor 1 (T1, T6): Patches anwenden und den Quelltext prüfen. Aufruf in ws: bash Mitlauf/schritt_neu.sh
set -euo pipefail
hier="${PRUEF:-./Mitlauf}"; py="${PYTHON:-python3}"
# Genau diese Patches und sonst nichts. Kommt einer dazu, kommt hier sein Name dazu. Im Stand mitlauf (Mitlauf/stand.txt) ist 07-beide der letzte. 07-fertig gehört zum Stand fertig, dort fehlt er nie, und bei mitlauf liegt er nie (T0, T1)
zweig=$("$py" "$hier/fassungen.py" zweig)
alle="01-sperren 02-rechnen 03-start 04-speicher 05-mitteilungen 06-live-anzeige 07-beide"
case "$zweig" in mitlauf) export PATCHES="${PATCHES:-$alle}" ;; *) export PATCHES="${PATCHES:-$alle 07-fertig}" ;; esac
ist=$(cd patches && ls -A | { grep -vx 'save_patches_here.md' || true; } | tr '\n' ' ')
[ "$ist" = "$(printf '%s.patch ' $PATCHES)" ] || { echo "::error::In patches/ liegt: ${ist:-nichts }(erwartet im Stand ${zweig:-ohne Namen}: $PATCHES)"; exit 1; }
# Sucht im Original, also vor den Patches: Hat Loop eine neue Stelle, die eine Pumpe anlegt oder etwas abgeben kann, ist sie keinem Weg zugeordnet, und es ist rot
original=$(mktemp -d); trap 'rm -rf "$original"' EXIT
git -C Loop archive HEAD | tar -x -C "$original"
"$py" "$hier/abgabewege.py" "$original"
vorn=(); zuletzt=()
for p in $PATCHES; do case "$p" in 0[1-6]-*) vorn+=("$p") ;; 07-*) zuletzt+=("$p") ;; *) echo "::error::Patch mit unbekannter Nummer: $p"; exit 1 ;; esac; done
for p in ${vorn[@]+"${vorn[@]}"}; do git apply "patches/$p.patch"; done
"$py" "$hier/wortgleich.py" .
"$py" "$hier/sperren_pruefen.py" .      # zuerst, dann steht der Name der fehlenden Sperre da und nicht nur „unverändert: rot“
# dreizehn.py prüft das Tor selbst. Auf dem Mac nicht nochmal, dort zählt jede Minute, und die Vorprüfung hat es am selben Stand schon getan.
if [ "${RUNNER_OS:-}" != macOS ]; then "$py" "$hier/dreizehn.py" .; fi
for p in ${zuletzt[@]+"${zuletzt[@]}"}; do git apply "patches/$p.patch"; done
"$py" "$hier/sperren_pruefen.py" .
"$py" "$hier/tor1.py" .
