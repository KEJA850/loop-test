#!/bin/bash
# Prüft alles, was ohne Mac geht. Läuft unter Linux mit Swift 6: pruefen.sh [knopf|uebersetzen]
# Der Mac braucht dieses Skript nicht.
set -euo pipefail
export NO_COLOR=1
hier="$(cd "$(dirname "$0")/.." && pwd)"
bau="${FINGERPROBE_BAU:-$HOME/fingerprobe-bau}"
was="${1:-alles}"
mkdir -p "$bau/quelle"
rsync -a --delete --exclude .build "$hier/" "$bau/quelle/"
cd "$bau/quelle"
if [ "$was" != uebersetzen ]; then
  nice -n 19 swift test -j 2 --scratch-path "$bau/swift" 2>&1 | grep -E "error|warning|Executed|passed|failed" | grep -vE "Test Case.*passed" | sort -u | head -60
fi
if [ "$was" != knopf ]; then
  m="$bau/attrappen"; rm -rf "$m"; mkdir -p "$m"
  modul() { nice -n 19 swiftc -emit-module -parse-as-library -swift-version 5 -module-name "$1" -I "$m" -emit-module-path "$m/$1.swiftmodule" "$2"; }
  modul UIKit attrappen/UIKit/UIKit.swift
  modul XCTest attrappen/XCTest.swift
  for fassung in 5 6; do
    nice -n 19 swiftc -typecheck -parse-as-library -warnings-as-errors -swift-version "$fassung" -module-name Fingerprobe -I "$m" App/*.swift
    echo "App, Swift $fassung: übersetzt"
  done
  nice -n 19 swiftc -typecheck -parse-as-library -warnings-as-errors -swift-version 5 -module-name FingerprobeUITests -I "$m" App/Stand.swift UITests/*.swift attrappen/Handspiel.swift
  echo "Tests für den Simulator: übersetzt"
  "$(dirname "$(readlink -f "$(command -v swiftc)")")/clang" -x objective-c -fobjc-arc -fblocks -fobjc-runtime=macosx -fobjc-exceptions -fsyntax-only -Wall -Wextra -Werror \
    -I attrappen/objc UITests/Handspiel.m
  echo "Handspiel.m: übersetzt"
  python3 projekt_machen.py --nur-sehen
  python3 geraet.py --probe
  python3 tabelle.py --probe
fi
