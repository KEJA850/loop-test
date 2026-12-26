#!/bin/bash
# Vorprüfung (T6a) auf Linux bei GitHub oder auf Kevins PC, ohne Mac und ohne Zugangsdaten.
#   vorpruefung.sh [alle|test|pruef|original|…] [ohne-beweise|nur-beweise]
#     alle            jede Fassung, die es in diesem Stand gibt. Das gilt auch ohne Angabe
#     ohne-beweise    alles außer Prüfung 9. Die langen Beweise der Bildschirme laufen dann in einem eigenen Teil mit nur-beweise
# Der Arbeitsordner ist Loops Original, darüber liegt unser Ordner (darueberlegen.py). So macht es der Ablauf bei GitHub, und so geht es auch auf Kevins PC:
#   Git Bash: Node und Chrome kommen vom PC, Swift und Prüfung 10 aus Ubuntu (swift_ubuntu.sh)      GLEICHZEITIG=3 bash Mitlauf/vorpruefung.sh
#   Ubuntu (wsl -d Ubuntu-24.04): schneller, aber dort fehlen Node und Chrome, die Prüfungen 7 bis 9 sind darum rot. Die Angaben zu Git braucht es wegen der Zeilenenden von Windows:
#     GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.autocrlf GIT_CONFIG_VALUE_0=true bash Mitlauf/vorpruefung.sh
# Dazu geht: PC_QUELLE="<Ordner loop-auswertung>" BAU_QUELLE="<Ordner bau>" (holt PC-Programm, Seite, Beispiele und Kern vorher frisch von dort), PYTHON=… (ein anderes Python, zum Beispiel eines mit yaml),
# CHROME=… (Chrome für Prüfung 9), GLEICHZEITIG=… (so viele Chrome zugleich), GRENZE=… (Sekunden für alle Prüfrunden der Vorlage zusammen, sonst 3600), KERN_BAU=… (Ordner, in den Swift baut, immer ein Weg dort, wo Swift läuft)
set -euo pipefail
cd "$(dirname "$0")/.."; py="${PYTHON:-$(command -v python3 || command -v python)}"; rot=0; datei=Mitlauf/datei-aus-dem-test.json; datei2=Mitlauf/datei-aus-der-fertigen.json
export PYTHON="$py" PYTHONUTF8=1 PYTHONDONTWRITEBYTECODE=1   # gilt damit auch für schritt_neu.sh, und die Umlaute stimmen auf dem PC
# In Git Bash gibt es kein Swift, dann kommt es aus Ubuntu. Geht auch das nicht, ist es rot. Bei GitHub und in Ubuntu gibt es kein cygpath, dort ändert das nichts
if ! command -v swift > /dev/null && command -v cygpath > /dev/null; then
  swift() { bash Mitlauf/swift_ubuntu.sh swift "$@"; }; swiftc() { bash Mitlauf/swift_ubuntu.sh swiftc "$@"; }; KERN_BAU="${KERN_BAU:-/var/tmp/loop-test-kern}"
fi
export KERN_BAU="${KERN_BAU:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/loop-test-kern}"   # außerhalb des Projekts, sonst kopierte Prüfung 5 alles Gebaute viermal mit
echt=""; rote=$(mktemp); aufraeumen() { rm -f "$rote"; [ -z "$echt" ] || rm -rf "$echt"; }; trap aufraeumen EXIT
schritt() { echo "== $1"; shift; "$@" || rot=1; }
# Welche Fassungen es hier gibt, sagt fassungen.py: alle vier, bei mitlauf nur test und pruef, sobald die Platzhalter der fertigen App in den Stand fertig umgezogen sind (T0)
liste=$("$py" Mitlauf/fassungen.py) || exit 1; read -ra alle <<< "$liste"; zweig=$("$py" Mitlauf/fassungen.py zweig)
fertig_da() { case " $liste " in *" fertig "*) return 0 ;; esac; return 1; }
umfang="${2:-alles}"; case "$umfang" in alles|ohne-beweise|nur-beweise) ;; *) echo "::error::Unbekannt: $umfang. Es gibt ohne-beweise und nur-beweise"; exit 1 ;; esac
if [ $# -gt 0 ] && [ "$1" != alle ]; then
  case "$1" in
    test|pruef) alle=("$1") ;;
    # Bei mitlauf liegen von der fertigen App höchstens Platzhalter, ohne 07-fertig. Daraus darf nie eine App entstehen
    fertig|fertig-automatik) [ "$zweig" != mitlauf ] || { echo "::error::Die Fassung $1 gibt es nur im Stand fertig, im privaten Projekt. Hier ist mitlauf"; exit 1; }; alle=("$1") ;;
    original) ;;
    *) echo "::error::Keine Fassung gewählt (${1:-leer})"; exit 1 ;;
  esac; export FASSUNG="$1"
fi

if [ -z "${GITHUB_ACTIONS:-}" ]; then
  # Auf Kevins PC: Die Patches werden gleich angewendet und danach wieder weggeräumt. Eigene Änderungen, die in keinem Patch stehen, gingen dabei verloren.
  offen=$(git submodule foreach --quiet 'git status --porcelain | sed "s#^#$name: #" | head -3')
  [ -z "$offen" ] || { echo "::error::In den Unterprojekten liegen Änderungen, die in keinem Patch stehen. Zuerst sichern oder Punkt 4 aus T1: $offen"; exit 1; }
  trap 'aufraeumen; git submodule foreach --quiet "git checkout -q -- . && git clean -fdq"' EXIT
  # Immer das frische PC-Programm nehmen: alle Programme aus diesem Ordner, nie einen Unterordner wie daten
  if [ -z "${PC_QUELLE:-}${BAU_QUELLE:-}" ]; then echo "Geprüft wird, was in Mitlauf liegt, nichts wird frisch geholt"; else
  : "${PC_QUELLE:?Ordner loop-auswertung angeben}"; [ -f "$PC_QUELLE/app_daten.py" ] || { echo "::error::In PC_QUELLE liegt kein app_daten.py: $PC_QUELLE"; exit 1; }
  # Seite, Beispiele, Kern und Vorlage genauso frisch, unverändert, nur ohne Gebautes. Zuerst nachsehen, dann erst ausräumen
  : "${BAU_QUELLE:?Ordner bau angeben}"
  for f in seite/bauen.mjs beispiele/liste.json kern/Package.swift ../mitlauf-design/vorlage.html ../mitlauf-design/tests/alle.mjs; do
    [ -f "$BAU_QUELLE/$f" ] || { echo "::error::In BAU_QUELLE fehlt $f: $BAU_QUELLE"; exit 1; }
  done
  mkdir -p Mitlauf/pc; rm -f Mitlauf/pc/*.py; cp "$PC_QUELLE"/*.py "$PC_QUELLE/DATENFORMAT.md" Mitlauf/pc/
  hole() { local von="$1" nach="$2"; shift 2; tar -C "$von" --exclude=.build --exclude=__pycache__ -cf - "$@" | tar -C "$nach" -xf -; }
  rm -rf Mitlauf/bau; mkdir -p Mitlauf/bau/vorlage
  hole "$BAU_QUELLE" Mitlauf/bau seite beispiele kern; hole "$BAU_QUELLE/../mitlauf-design" Mitlauf/bau/vorlage vorlage.html tests
  [ -d Mitlauf/bau/seite/app ] || echo "Fehlt noch: Mitlauf/bau/seite/app, das macht node bau/seite/bauen.mjs"
  fi
fi

seite_da() { [ -f Mitlauf/Test/Webansicht.swift ]; }   # ab dieser Datei sind Seite und Kern Pflicht (T5, T19)
seite_dran() {   # Ausgang 0: Es wird geprüft. Sonst steht da, warum nicht
  seite_da || { echo "Fehlt noch: Seite und Kern. Geprüft wird ab Mitlauf/Test/Webansicht.swift (T19)"; return 1; }
  case " ${alle[*]} " in *" test "*|*" pruef "*) return 0 ;; esac
  echo "Die Seite gehört nicht zu ${alle[*]}, hier nicht geprüft"; return 1
}
parsen() {   # jede eigene und jede von einem Patch geänderte Swift-Datei, einmal je Schalter. Den Kern in Mitlauf/bau übersetzt Prüfung 3 ganz
  local s f gut=0 schalter=TESTFASSUNG alle_dateien=() zusammen=() einzeln=(); local -A schon=(); if fertig_da; then schalter="TESTFASSUNG VOLLFASSUNG"; fi
  mapfile -t alle_dateien < <({ find Mitlauf -path Mitlauf/bau -prune -o -name '*.swift' -print; for m in Loop LoopOnboarding; do git -C "$m" diff --name-only | sed "s#^#$m/#"; done; } | grep '\.swift$' | sort)
  # Zuerst alle auf einmal, das geht viel schneller. Nur zwei Dateien mit gleichem Namen verträgt swiftc dabei nicht. Ist etwas rot, dann jede für sich, damit der Name dasteht
  for f in "${alle_dateien[@]}"; do if [ -z "${schon[${f##*/}]:-}" ]; then zusammen+=("$f"); schon[${f##*/}]=ja; else einzeln+=("$f"); fi; done
  for s in $schalter; do
    if swiftc -parse -D "$s" "${zusammen[@]}" > /dev/null 2>&1; then set -- ${einzeln[@]+"${einzeln[@]}"}; else set -- "${alle_dateien[@]}"; fi
    for f in "$@"; do swiftc -parse -D "$s" "$f" > /dev/null || { echo "::error::$f lässt sich mit $s nicht lesen"; gut=1; }; done
  done; return $gut
}
kern() {   # Gibt es den Ordner, ist sein Test Pflicht (T6a)
  local aus gut=0
  if [ ! -f Mitlauf/bau/kern/Package.swift ]; then
    if seite_da; then echo "::error::Der Kern fehlt: Mitlauf/bau/kern/Package.swift gibt es nicht"; return 1; fi
    echo "Fehlt noch: der Kern (Mitlauf/bau/kern)"; return 0
  fi
  aus=$(mktemp)
  swift test --package-path Mitlauf/bau/kern --scratch-path "$KERN_BAU" > "$aus" 2>&1 || { grep -E 'error:|failed|not found' "$aus" | head -20 || true; tail -3 "$aus"; echo "::error::Die Tests des Kerns sind rot oder laufen nicht (Mitlauf/bau/kern)"; gut=1; }
  # Fehlen die Beispiele oder der Vertrag daneben, überspringt der Kern BeispieleDerBrueckeTests und zwei andere und ist trotzdem grün. Dann hat niemand nachgesehen, ob Seite und Kern sich verstehen. Unter Linux gibt es keinen Grund, etwas zu überspringen
  if grep -E "^Test Case '.*' skipped" "$aus"; then
    echo "::error::Der Kern hat Tests übersprungen, vermutlich fehlt etwas in Mitlauf/bau/beispiele"; gut=1
  fi
  if [ $gut -eq 0 ] && ! grep -qE 'BeispieleDerBrueckeTests.*passed' "$aus"; then echo "::error::Aus BeispieleDerBrueckeTests lief kein einziger Test"; gut=1; fi
  [ $gut -ne 0 ] || echo "Kern: $(grep -E 'Executed [0-9]+ tests' "$aus" | tail -1 | xargs)"
  rm -f "$aus"; return $gut
}
paket() {     # Zuerst der Kern, dann das zweite Paket. Dessen Test mit TESTFASSUNG schreibt eine Datendatei dorthin, wo PRUEFDATEI zeigt (T26), der mit VOLLFASSUNG eine in Format 2 (F27). Die alten zuerst weg, sonst prüft Nummer 4 die vom letzten Mal
  local gut=0 hier; kern || gut=1
  [ -f Mitlauf/Package.swift ] || { echo "Paket kommt mit T10"; return $gut; }
  hier=$( (pwd -W) 2>/dev/null || pwd); rm -f "$datei" "$datei2"
  { PRUEFDATEI="$hier/$datei" swift test --package-path Mitlauf -Xswiftc -DTESTFASSUNG && { ! fertig_da || PRUEFDATEI="$hier/$datei2" swift test --package-path Mitlauf -Xswiftc -DVOLLFASSUNG; }; } || gut=1
  return $gut
}
datendatei() {   # Pflicht, sobald eine eigene Datei den Namen der Datendatei bildet (loop-test-JJJJ-MM-TT.json, in der fertigen App loop-daten-JJJJ-MM-TT.json)
  local gut=0
  if [ ! -f "$datei" ] && ! grep -rqs --include='*.swift' 'loop-test-' Mitlauf/Gemeinsam Mitlauf/Test; then echo "Datendatei kommt mit T26"; else "$py" Mitlauf/datei_pruefen.py Mitlauf/pc "$datei" || gut=1; fi
  if ! fertig_da; then echo "Die Datendatei der fertigen App gibt es in diesem Stand nicht"
  elif [ ! -f "$datei2" ] && ! grep -rqs --include='*.swift' 'loop-daten-' Mitlauf/Gemeinsam Mitlauf/Fertig; then echo "Datendatei der fertigen App kommt mit F27"; else "$py" Mitlauf/datei_pruefen.py Mitlauf/pc "$datei2" || gut=1; fi
  return $gut
}
projekt() {  # an einer Kopie, das Projekt selbst bleibt unberührt
  local tmp f gut=0; tmp=$(mktemp -d)
  for f in "${alle[@]}"; do rm -rf "$tmp/ws"; mkdir "$tmp/ws"; cp -r Loop Mitlauf "$tmp/ws/"; "$py" Mitlauf/projekt_vorbereiten.py "$f" "$tmp/ws" || gut=1; done
  rm -rf "$tmp"; return $gut
}

laufe() {   # laufe <Name> <Befehl …>: rot bei einem Fehler, und auch, wenn das Programm gar nichts sagt. Dann hat es nichts geprüft
  local name="$1" aus; shift
  if ! aus=$("$@" 2>&1); then echo "$aus" | tail -400; echo "$aus" >> "$rote"; echo "::error::$name: rot"; return 1; fi
  if [ -z "$aus" ]; then echo "::error::$name: Das Programm sagt nichts, also hat es nichts geprüft"; return 1; fi
  echo "$name: $(echo "$aus" | tail -1 | cut -c1-200)"
}
node_da() { command -v node > /dev/null || { echo "::error::Node fehlt, ohne Node ist die Seite nicht geprüft (in Ubuntu: apt install nodejs, vorher Kevin fragen)"; return 1; }; }
anordnen() {   # Seite, Beispiele und Vorlage finden einander nur, wenn bau, mitlauf-design und loop-auswertung nebeneinander liegen wie auf Kevins PC. Im Projekt liegen sie anders, darum hier eine Kopie. Eine echte: über eine Verknüpfung täte bauen.mjs nichts
  [ -z "$echt" ] || return 0
  local d; for d in seite beispiele vorlage; do [ -d "Mitlauf/bau/$d" ] || { echo "::error::Mitlauf/bau/$d fehlt, die Seite ist nicht geprüft"; return 1; }; done
  echt=$(mktemp -d); mkdir "$echt/bau" "$echt/bin"
  cp -r Mitlauf/bau/seite Mitlauf/bau/beispiele "$echt/bau/"; cp -r Mitlauf/bau/vorlage "$echt/mitlauf-design"; cp -r Mitlauf/pc "$echt/loop-auswertung"
  # Die Prüfungen der Vorlage rufen python, in Ubuntu heißt es python3
  printf '#!/bin/bash\nexec "%s" "$@"\n' "$py" > "$echt/bin/python"; chmod +x "$echt/bin/python"; command -v python > /dev/null || PATH="$PATH:$echt/bin"
}
beispiele() {   # Prüfung 7. Dass der Swift-Kern dieselben Beispiele liest, prüft Nummer 3
  seite_dran || return 0
  anordnen || return 1
  local f gut=0
  for f in pruefen ablaeufe warteschlangen; do laufe "$f.py" "$py" "$echt/bau/beispiele/$f.py" || gut=1; done
  node_da || return 1
  laufe blatt_probe.mjs node "$echt/bau/beispiele/blatt_probe.mjs" || gut=1
  laufe pruefen.mjs node "$echt/bau/seite/pruefen.mjs" || gut=1
  laufe "bauen.mjs, passen Vorlage und Seite zu den Teilen" node "$echt/bau/seite/bauen.mjs" --nur-sehen || gut=1
  return $gut
}
vergleich() {   # Prüfung 8
  seite_dran || return 0
  local f gut=0
  laufe "Farben" "$py" Mitlauf/vergleich/anzeige.py Mitlauf || gut=1
  node_da || return 1
  anordnen || return 1
  laufe "Zufallslagen" node Mitlauf/vergleich/seite.mjs "$echt/bau/seite" "$echt/lagen.jsonl" || return 1
  # Das kleine Programm im Kern braucht den Kern neben sich und aus Gemeinsam/Anzeige alles, was ohne Apples Bausteine auskommt
  cp -r Mitlauf/bau/kern "$echt/bau/" && cp -r Mitlauf/vergleich "$echt/" || { echo "::error::Seite und Kern nicht verglichen, Mitlauf/bau/kern oder Mitlauf/vergleich fehlt"; return 1; }
  for f in Mitlauf/Gemeinsam/Anzeige/*.swift; do
    if [ -f "$f" ] && ! grep -qE '^ *import +(SwiftUI|UIKit|WidgetKit|ActivityKit)' "$f"; then cp "$f" "$echt/vergleich/Sources/Vergleich/"; fi
  done
  laufe "Seite gegen Kern" swift run --package-path "$echt/vergleich" --scratch-path "$KERN_BAU-vergleich" Vergleich "$echt/lagen.jsonl" || gut=1
  return $gut
}
vorlage() {   # Prüfung 9. Die 90 Tage und die Zeit je Rückfrage stecken in alle.mjs (runde17/tag/a2-neunzig-tage.mjs)
  seite_dran || return 0
  node_da || return 1
  anordnen || return 1
  local gut=0
  local pc="${PROGRAMFILES:-}/Google/Chrome/Application/chrome.exe"      # auf Kevins PC steht Chrome nicht im PATH
  export CHROME="${CHROME:-$(command -v google-chrome || command -v google-chrome-stable || command -v chromium || command -v chromium-browser || { [ -f "$pc" ] && cygpath -m "$pc"; } || true)}"
  export GRENZE="${GRENZE:-3600}"      # Sekunden für alle Prüfrunden zusammen. Ist der Rechner voll, reichen die 400 aus alle.mjs nicht, am 26.12.2026 auch 1800 nicht. Wird abgebrochen, ist es trotzdem rot
  if [ "$(id -u)" = 0 ]; then export CHROME_ARGS="--no-sandbox ${CHROME_ARGS:-}"; fi   # In Ubuntu auf Kevins PC läuft alles als root, da startet Chrome sonst nicht
  [ -n "$CHROME" ] || { echo "::error::Chrome fehlt, ohne Chrome laufen die Beweise der Vorlage nicht. Wo er liegt, sagst du mit CHROME=…"; return 1; }
  # Die Beweise sind für die Schrift am PC gemacht (Segoe UI) und prüfen selbst mit 15 % breiterem Text, denn das iPhone schreibt 3 bis 11 % breiter (gemessen am 26.12.2026 an Bildern aus dem Simulator).
  # Die Schrift, die Linux sonst nimmt (DejaVu Sans), ist vor allem fett noch viel breiter als Apples. Liberation Sans ist so breit wie die am PC und kommt mit Chrome mit. Fehlt sie, bleibt es bei der breiten, und die Beweise sind eher rot als grün
  if [ "$(uname -s)" = Linux ]; then
    { echo '<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd"><fontconfig><include ignore_missing="yes">/etc/fonts/fonts.conf</include>'
      local s; for s in sans-serif system-ui "DejaVu Sans"; do echo "<match target=\"pattern\"><test name=\"family\"><string>$s</string></test><edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>Liberation Sans</string></edit></match>"; done
      echo '</fontconfig>'; } > "$echt/schrift.conf"
    # Unter Linux rundet Chrome jede Buchstabenbreite auf ganze Punkte. Am PC und am iPhone nicht, so auch hier nicht
    export CHROME_ARGS="--font-render-hinting=none ${CHROME_ARGS:-}"
    export FONTCONFIG_FILE="$echt/schrift.conf"; echo "Schrift: $(fc-match system-ui 2>/dev/null || echo unbekannt)"
  fi
  laufe "Beweise der Vorlage im Winter" node "$echt/mitlauf-design/tests/alle.mjs" || gut=1
  ABSTAND=120 laufe "Beweise der Vorlage im Sommer" node "$echt/mitlauf-design/tests/alle.mjs" || gut=1
  # In der Sammelmeldung fehlt, welcher Bildschirm und welcher Text es ist. Darum jeden roten Beweis noch einmal für sich, höchstens zwölf. Rot bleibt es in jedem Fall
  if [ $gut -ne 0 ]; then
    local r; while IFS= read -r r; do
      echo "-- $r, noch einmal allein:"
      if (cd "$echt/mitlauf-design/tests/$(dirname "$r")" && timeout 180 node "$(basename "$r")" "$echt/mitlauf-design/vorlage.html" > "$echt/allein.txt" 2>&1); then echo "   allein ist er grün"; else grep -A14 -E 'FEHLER|ABBRUCH|KONSOLE|Error' "$echt/allein.txt" | head -60 || tail -5 "$echt/allein.txt"; fi
    done < <(sed -nE 's#^ *FEHLER (runde[0-9]+/[^ ]+\.mjs).*#\1#p' "$rote" | sort -u | head -12)
    while IFS= read -r r; do
      echo "-- $r.mjs, noch einmal allein:"; mkdir -p "$echt/allein"
      (cd "$echt/mitlauf-design/tests" && timeout 180 node "$r.mjs" "file://$echt/mitlauf-design/vorlage.html" "$echt/allein" 2>&1 | grep -v '^ *ok ' | tail -25 | cut -c1-600) || true
    done < <(sed -nE 's#^FEHLER (foto|wege|aussen):.*#\1#p' "$rote" | sort -u)
  fi
  return $gut
}
loops_rechnung() {   # Prüfung 10: Loops eigener Rechenteil mit unseren Patches und Dateien, in Ubuntu ohne Mac. Falsche Namen und falsche Zahlen fallen so vor dem ersten Mac-Lauf auf
  [ -f Mitlauf/loopprobe.sh ] || { echo "::error::Mitlauf/loopprobe.sh fehlt, Loops Rechnung ist nicht geprüft"; return 1; }
  if command -v swift > /dev/null && [ "$(type -t swift)" = file ]; then bash Mitlauf/loopprobe.sh "$KERN_BAU-loop"; else bash Mitlauf/swift_ubuntu.sh bash Mitlauf/loopprobe.sh "$KERN_BAU-loop"; fi
}
if [ "$umfang" = nur-beweise ]; then
  # Die Seite allein, der Rest läuft im anderen Teil mit ohne-beweise. Fehlt die Webansicht, gibt es noch nichts zu beweisen
  schritt "9 Beweise der Vorlage" vorlage
  [ $rot -eq 0 ] && echo "Beweise grün, die anderen Prüfungen laufen im anderen Teil" || echo "::error::Beweise rot"
  exit $rot
fi
schritt "6 Dateien öffnen, Schalter vergleichen" "$py" Mitlauf/dateien_pruefen.py
schritt "1 Tor 1" bash Mitlauf/schritt_neu.sh
schritt "2 Swift lesen" parsen
schritt "3 Paket" paket
schritt "4 Datendatei" datendatei
schritt "5 Projekt vorbereiten" projekt
schritt "7 Beispiele zu Seite und Kern" beispiele
schritt "8 Seite gegen Kern" vergleich
schritt "10 Loops Rechnung ohne Mac" loops_rechnung
if [ "$umfang" = ohne-beweise ]; then echo "== 9 Beweise der Vorlage: hier nicht, sie laufen im eigenen Teil „Beweise der Bildschirme“ von „4. Vorprüfung der Testfassung“"; else schritt "9 Beweise der Vorlage" vorlage; fi
[ $rot -eq 0 ] && echo "Vorprüfung grün" || echo "::error::Vorprüfung rot, es startet kein Mac"
exit $rot
