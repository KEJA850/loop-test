# Die Hülle

Der Swift-Teil von „Loop Test“ zwischen Seite, Kern und iOS. Vertrag: `bau/bruecke.md`, vor allem 3.5, 4.2, 7 und 7.1. Wie weit alles ist, steht in `STAND.md`.

## Was wo steht

| Ordner | Inhalt |
|---|---|
| `Mitlauf/Test/` | die Dateien, wie sie später im Projekt heißen |
| `Tests/` | Tests für alles, was mit `Foundation` auskommt |
| `attrappen/` | nachgebaute Köpfe von UIKit, WebKit, PhotosUI und XCTest. `pruefen.sh` übersetzt damit am PC auch den Rest |
| `probe/` | die echte Seite in Chrome, dahinter die echte Hülle mit dem echten Kern |
| `d2/` | das kleine Mac-Projekt ohne Loop (Lauf D2), mit Simulator-Tests und dem Ablauf für GitHub |
| `absichtlich.py` | baut absichtliche Fehler ein, jeder muss auffallen |

## Welche Datei was tut

| Datei | Aufgabe | Braucht |
|---|---|---|
| `Seitenlauf` | **alle Entscheidungen über die Seite:** wann neu bauen, wann aufgeben, was in welcher Reihenfolge | Foundation |
| `Huellenuhr`, `Echtuhr` | Uhr, Wartezeiten nur im Vordergrund, jede volle Minute | Foundation |
| `Nachrichtenkopf` | die wenigen Felder, die die Hülle aus einer Nachricht selbst liest | Foundation |
| `Hintergrundzeit` | Zeit im Hintergrund holen und immer beenden | Foundation |
| `Teilablauf` | Dateien bauen, Menü, was als gesendet zählt | Foundation |
| `Fotoablage`, `Seitenquelle` | Foto unter neuer Kennung ablegen; was es unter `seite://app/` gibt; Höhe unter der Tastatur | Foundation |
| `TestDatei` | sammelt für „Daten an Kevin senden“ alles ein, lässt den Kern die zwei Dateien schreiben und legt sie ab (T26) | Foundation |
| `Tagesdateien` | Loops Durchgänge, je Tag eine Datei unter `durchgaenge/` (T10) | Foundation |
| `Appangaben` | Fassung, Baunummer, iPhone und iOS für die Datendatei | Foundation |
| `Startzeiten` | wie lange jeder Schritt bis zum ersten Bild dauert, für Startprotokoll und „Prüfbau“ | Foundation |
| `Notseitenlauf` | was auf der Notseite steht und was ihre Knöpfe tun | Foundation |
| `Apphuelle` | verbindet alles mit dem Kern. Hier stehen auch die Protokolle für die anderen Teile | Foundation |
| `Webansicht`, `Notseite`, `Geraet`, `Bildrechner` | dünne Schicht: WebKit, UIKit, Fotos | iOS |
| `Pruefschalter`, `Pruefseite`, `Erfundenes`, `Pruefbau` | nur im Prüfbau: absichtliche Fehler, die Seite „Prüfbau“, erfundene Einträge | nur `Pruefbau` iOS |

## Prüfen am PC (Git Bash, Swift läuft in Ubuntu)

`<bau>` ist der Ordner `bau` in der Schreibweise `/mnt/c/…`.

| Aufruf | Prüft |
|---|---|
| `MSYS_NO_PATHCONV=1 wsl.exe -d Ubuntu-24.04 -- bash "<bau>/huelle/werkzeug/ubuntu.sh" test` | die Entscheidungen, mit gespielter Uhr und Seite, dazu mit dem echten Kern. `env PRUEFBAU=0` davor prüft die Fassung ohne Prüfbau, `LAEUFE=…` macht den Zufallstest länger |
| `… bash "<bau>/huelle/attrappen/pruefen.sh"` | übersetzt die dünne Schicht, das Mac-Projekt und die Simulator-Tests gegen Attrappen |
| `… bash "<bau>/huelle/werkzeug/ubuntu.sh" bauen`, dann `node probe/d2.mjs [Fall]` | dieselben Fälle wie Lauf D2, mit der echten Seite in Chrome |
| `… bash "<bau>/huelle/werkzeug/teste_pruefen.sh"` | was der Ablauf wiederholt und was rot bleibt, mit gespieltem xcodebuild |
| `node probe/tipps.mjs` | schnelle Zahlen mit Komma, auch mit zwei Daumen. Eine andere Seite mit `APP_SEITE=<Ordner>` davor |
| `node probe/drehbuch.mjs` | jedes Drehbuch aus den Simulator-Tests |
| `… python3 "<bau>/huelle/absichtlich.py" [--teil=1/3]` | absichtliche Fehler |
| `python d2/projekt_machen.py --nur-sehen` | passt die Projektdatei noch zu den Dateien? |

## Lauf D2 am Mac
Zwei Testklassen: `D2Tests` (Buchen, Beenden, Sperren, Hängen) und `SchriftTests` (passt alles aufs kleinste iPhone, auch in der größten Schrift). Der Ablauf startet sie nacheinander auf zwei Geräten. Am PC spielt `node probe/drehbuch.mjs Schrift` dieselben Bildschirme in Chrome, mit `SCHRIFTART=Verdana` davor als Gegenprobe.

`xcodebuild -project d2/LoopTestKlein.xcodeproj -scheme LoopTestKlein -destination 'platform=iOS Simulator,name=iPhone 17' test`. Es braucht kein weiteres Programm. Kommt eine Swift-Datei dazu, zuerst `python3 d2/projekt_machen.py`, sonst bricht der Ablauf gleich am Anfang ab.

Im öffentlichen Projekt läuft es als „3. Kleine App ohne Loop“ (`3-kleine-app.yml`), die Vorlage dafür ist `d2/github/lauf-d2.yml`. **Hülle und Kern gehören immer zusammen hinauf:** Ändert der Kern etwas in `Anschluss.swift`, übersetzt die eine ohne den anderen nicht.
