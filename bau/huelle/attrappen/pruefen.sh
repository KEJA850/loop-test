#!/bin/bash
# Uebersetzt die duenne Schicht (UIKit, WebKit) gegen Attrappen, in beiden Fassungen, dazu das kleine Mac-Projekt.
# Findet Tippfehler, falsche Namen und falsche Typen, so weit die Attrappen stimmen. Laeuft in Ubuntu, nach ubuntu.sh bauen.
# Jede Warnung zaehlt als Fehler.
set -euo pipefail
export NO_COLOR=1
bau="$(cd "$(dirname "$0")/../.." && pwd)"
ziel="${HUELLE_BAU:-/root/huelle-bau}"
m="$ziel/attrappen"
rm -rf "$m"; mkdir -p "$m/quelle"
rsync -a --delete "$bau/huelle/" "$m/quelle/huelle/"
cd "$m"
kern="$(find "$bau/kern/Sources/Kern" -name '*.swift')"
baue() { nice -n 19 swiftc -emit-module -parse-as-library -module-name "$1" -I . -emit-module-path "$1.swiftmodule" "${@:2}"; }
while IFS= read -r d; do kerndateien+=("$d"); done <<< "$kern"
baue Kern -swift-version 6 "${kerndateien[@]}"
for a in UIKit WebKit PhotosUI UniformTypeIdentifiers; do baue "$a" -swift-version 5 "$m/quelle/huelle/attrappen/$a.swift"; done
# Diese Datei braucht Apples CoreFoundation, die gibt es hier nicht einmal als Attrappe. Nur die Schreibweise.
swiftc -frontend -parse quelle/huelle/Mitlauf/Test/Bildrechner.swift
test=(); for d in quelle/huelle/Mitlauf/Test/*.swift; do [ "$(basename "$d")" = Bildrechner.swift ] || test+=("$d"); done
echo 'import UIKit
enum Bildrechner { static func verkleinert(_ daten: Data) -> Data? { nil } }' > Bildrechner.swift
[ -e quelle/huelle/Mitlauf/Test/TestTexte.swift ] || test+=("quelle/huelle/d2/App/TestTexte.swift")
pruefe() { nice -n 19 swiftc -typecheck -parse-as-library -warnings-as-errors -swift-version 5 -I . "$@"; }
pruefe -module-name Loop -D TESTFASSUNG "${test[@]}" Bildrechner.swift && echo "Fassung test: uebersetzt"
pruefe -module-name Loop -D TESTFASSUNG -D PRUEFBAU "${test[@]}" Bildrechner.swift && echo "Fassung pruef: uebersetzt"
app=(quelle/huelle/d2/App/*.swift quelle/huelle/d2/Gespielt/*.swift)
alle=("${test[@]}"); alle=("${alle[@]/quelle\/huelle\/d2\/App\/TestTexte.swift/}")
sauber=(); for d in "${alle[@]}"; do [ -n "$d" ] && sauber+=("$d"); done
if ls quelle/huelle/d2/App/*.swift >/dev/null 2>&1; then
  pruefe -module-name LoopTestKlein -D TESTFASSUNG -D PRUEFBAU "${sauber[@]}" "${app[@]}" Bildrechner.swift && echo "Kleines Mac-Projekt: uebersetzt"
fi
baue XCTest -swift-version 5 quelle/huelle/attrappen/XCTest.swift
# Auch hier: Apples CoreGraphics gibt es nicht, darum nur die Schreibweise.
swiftc -frontend -parse quelle/huelle/d2/UITests/Bildrand.swift
echo 'import XCTest
@MainActor enum Bildrand { static func lies(_ foto: XCUIScreenshot) -> [Marke.Farbe] { [] } }' > Bildrand.swift
"$(dirname "$(readlink -f "$(command -v swiftc)")")/clang" -x objective-c -fobjc-arc -fblocks -fobjc-runtime=macosx -fobjc-exceptions -fsyntax-only -Wall -Wextra -Werror \
  -I quelle/huelle/attrappen/objc quelle/huelle/d2/UITests/Fingerspiel.m
echo 'import Foundation
enum Fingerspiel { static func tippe(_ finger: [[NSNumber]]) -> String? { nil } }' > Fingerspiel.swift
uitests=(); for d in quelle/huelle/d2/UITests/*.swift; do [ "$(basename "$d")" = Bildrand.swift ] || uitests+=("$d"); done
pruefe -module-name LoopTestKleinUITests "${uitests[@]}" Bildrand.swift Fingerspiel.swift && echo "Simulator-Tests: uebersetzt"
