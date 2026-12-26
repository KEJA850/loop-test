# Was die Regeln von außen brauchen

`regeln.js` läuft am PC und in der App unverändert. Alles, was dort verschieden ist, hat einen Namen in Großbuchstaben. Am PC steht er in `gespielt.js`, in der App in `vor.js` oder `nach.js`. `pruefen.mjs` liest diese Tabelle: Fehlt ein Name hier oder am PC, wird nicht gebaut.

Zeiten sind ganze Minuten seit `NULLPUNKT`. Tage sind Tage seit 1970 nach der Uhr des iPhones (`tagNr`).

| Name | Bedeutung | In der App |
|---|---|---|
| `NULLPUNKT` | fester Augenblick, in Minuten seit 1970 (Weltzeit). Am PC 0 Uhr des gespielten Tages | irgendein fester Augenblick, nie „heute 0 Uhr“. Darf sich nicht ändern, solange die Seite offen ist |
| `JETZT` | jetzt, ganze Minute. Ändert nur `uhrGeht` | beim Laden setzen, danach jede Minute und bei jedem Stand `uhrGeht(neu)` |
| `GENAU` | `GENAU()` ist jetzt mit Sekunden, als Bruchteil einer Minute | aus der Uhr des iPhones |
| `ZONEN` | Liste `{zone, abstaende: [{ab, abstand}]}`: Minuten vor der Weltzeit, je Zeitpunkt. Zuerst die jetzige Zeitzone, dann die übrigen, die jüngste zuerst. Der erste Abstand gilt auch davor | `uhr.zonen`. Bei einer anderen Zeitzone `zoneNeu(liste)` |
| `TESTBEGINN` | Zeitpunkt | `test_beginn` |
| `LERNTBIS` | `LERNTBIS()`: bis dahin gibt es keinen Vergleich | Testbeginn plus 24 Stunden (T16) |
| `IST` | `IST("uhr_neu")`: Gilt diese Lage gerade? | `lagen`, dazu `unlesbar` aus `zustand`. `fehler` und `unklar` gibt es dort nicht, also nein |
| `HINWEIS` | `HINWEIS()`: die eine Lage, die oben auf „Heute“ steht, oder `null` | `hinweis` |
| `ERLEDIGT` | `ERLEDIGT(lage)`: Sie hat den Hinweis beantwortet | nichts tun, der nächste Stand sagt es |
| `ANGABE` | `ANGABE()`: `{fassung, ablauf (Tag), tage, zuckerwerte}` | `app` und `daten` |
| `ZUCKER` | `ZUCKER()`: `{zustand, wert, pfeil, wort, zeit, letzter: {wert, zeit}, erster}`. `wort` ist nur die Richtung, „tief“ und „hoch“ rechnet die Seite. `letzter.wert` ist eine Zahl oder „TIEF“ oder „HOCH“. Die Regeln fragen nie direkt, sondern `zucker()`: Ab 15 Minuten, aus der Zukunft und ohne einen einzigen Wert gilt etwas anderes | `zucker`, `erster` aus `sensor.erster_wert_gegen` |
| `KURVE` | `KURVE()`: `[[Zeitpunkt, Wert], …]`, letzte 6 Stunden, darf leer sein | `kurve` |
| `WIRKT` | `WIRKT()`: `null` oder `{insulin, essen, insulin_kurve, essen_kurve}`, je 25 Werte | `wirkt` |
| `NEUSEITDEM` | `NEUSEITDEM()`: `{alles, eintraege, notizen, sonst}` | `daten.neu_seitdem` |
| `TESTENDE` | `TESTENDE()`: 0, 1 oder 2 | `daten.test_ende` |
| `TEILMENUE` | Inhalt des gemalten Teilen-Menüs | nie gebraucht, das Menü macht iOS |
| `RECHNE` | `RECHNE(id, blatt)`: Loop soll jetzt rechnen | nichts tun, das macht der Kern |
| `MERKALT` | `MERKALT(eintrag)`: Stand vor einer Änderung merken, für die Datei | nichts tun, das macht der Kern (`frueher`) |
| `FUEHRE` | `FUEHRE(aktion, angabe)`: ein Knopf wurde getippt | hier hängt sich die Brücke ein, siehe unten |
| `GETIPPT` | `GETIPPT()`: nach jedem Tipp und jedem Buchstaben | `sichern`, wenn sich am Blatt etwas geändert hat |
| `GEZEICHNET` | `GEZEICHNET()`: Die Seite ist fertig gezeichnet | `gezeichnet` |
| `SUCHEN` | `SUCHEN()`: Sensor suchen. Danach `gesucht(gefunden, erst)` | `sensor_suchen` und das Ereignis dazu |
| `VORBEREITEN` | `VORBEREITEN()`: Dateien bauen. Danach `S.blatt` setzen | `teilen` und das Ereignis dazu |
| `IPHONE` | `IPHONE()`: Einstellungen des iPhones öffnen | `einstellungen_oeffnen` |
| `BILDWAHL` | `BILDWAHL()`: Foto aussuchen | `foto_waehlen` |
| `A` | Aussehen: `{design, modus, bild, aussen}` | `eigenes.aussehen` |
| `ANZIEHEN` | `ANZIEHEN()`: Aussehen hat sich geändert, ruft `kleide()` | `aussehen_setzen` |
| `STATUS` | `STATUS()`: Leiste mit Uhr und Netz | leeres `<div class="status">`, die Leiste malt iOS |
| `STRICH` | `STRICH()`: Strich am unteren Rand | leer |
| `AUSSEN` | `AUSSEN(blatt)`: Startbildschirm oder Sperrbildschirm, sonst leer | leer |
| `LOS` | `LOS()`: letzte Zeile von `regeln.js` | `laden` schicken, nach dem ersten Stand `W` und `S` setzen und zeichnen |

## Die Seite für die App
`bauen.mjs` schreibt sie nach `bau/seite/app/`: `index.html` (aus `app.html`), `seite.css` (dazu `app.css`) und `seite.js` (`vor.js`, `regeln.js`, `nach.js` hintereinander). Nichts davon ist gespielt, nichts braucht das Netz. `pruefen.mjs` hält das fest.

| Zwischen Seite und Hülle | |
|---|---|
| Seite an Hülle | `window.webkit.messageHandlers.kern.postMessage(text)`, `text` ist ein Auftrag als JSON |
| Hülle an Seite | `vomKern(text)`, `text` ist ein Stand als JSON. Mit `callAsyncJavaScript` und `arguments`, nie als Programmtext |
| Fassung | `seite` in `laden` sind 12 Zeichen aus dem Inhalt der drei Dateien. Zwei gleiche heißen: dieselbe Seite |

`#telefon` füllt den ganzen Bildschirm und liegt direkt im `<body>`, nur dann folgt alles der Wahl hell oder dunkel. Die Ränder kommen aus `env(safe-area-inset-…)`. Ändert die Hülle die Höhe der Webansicht (Tastatur), merkt die Seite es selbst.

## Was die Regeln der Brücke geben

| Name | Wofür |
|---|---|
| `vorschau(aktion, angabe)` | Probelauf an einer Kopie: `{W, S, bucht}`. `bucht` sagt, ob etwas gespeichert würde. `S` daraus ist genau das `danach` für den Kern. Nicht für die Aktionen in `OHNE_PROBE` |
| `jedeZeit(S, f)` | wendet `f` auf jede Zeit im Blatt an („vor so vielen Minuten“). Daraus werden beim Sichern Zeitpunkte: `JETZT - vor` |
| `uhrDerPumpe(S)` | dann ist `vor` der Unterschied der zwei Uhren und keine Zeit. Gesichert wird der Abstand zur Weltzeit (`felder.pumpe_abstand`) |
| `genau(t)` | dieselbe Zeit mit den Sekunden vom ersten Tippen, wenn sie „Jetzt“ gewählt gelassen hat. Die zwei Hälften von „Eintragen“ haben je eigene (`S.um`, `S.umPumpe`) |
| `stehtFest(S)`, `festesFeld(S)` | läuft „Jetzt“ noch mit, oder steht die Uhrzeit schon fest? Für das ganze Blatt und für jedes Zeitfeld |
| `FEST`, `S.fest` | Zeitpunkt → Abstand. In `FEST` trägt die Brücke bei jedem Stand jede gespeicherte Zeit ein, deren Abstand nicht der jetzige ist, auch `essen_zeit`, `geplant` und `abgebrochen`. In `S.fest` stehen die Zeiten des offenen Blatts, sie verschwinden mit ihm |
| `hier(t)`, `uhrHier(t)`, `tagHeute()` | dasselbe mit der jetzigen Zeitzone, für alles, was weder aus einem Eintrag noch aus dem Blatt kommt |
| `abstandUm(t)` | mit welchem Abstand eine Zeit hinübergeht. Verstellt sie eine alte Zeit, ist es der ihrer Zeitzone (`wieDort`) |
| `wieDort(s, von, neu)` | Nur die Tasten + und − bleiben in der Zeitzone der Zeit, die beim Öffnen dastand. „Jetzt“ und „vor 30 Min.“ zählen von jetzt und haben die jetzige Zeitzone (Vertrag 2.1, bestätigt am 25.12.2026). Sonst stünde neben „Jetzt“ eine andere Uhrzeit als oben am iPhone |
| `uhrGeht(neu)`, `zoneNeu(zonen)` | die Uhr läuft weiter, die Zeitzone ist anders. Offene Blätter behalten ihre Uhrzeit, die Uhr der Pumpe auch |
| `frageNeu(S)` | offene Rückfrage neu rechnen, nach jedem neuen Stand. Fenster mit „Verstanden“ und „Nicht gespeichert“ bleiben |
| `nochmalAnders()` | vor „Nochmal speichern“: Ist die Rückfrage dahinter (`S.gefragt`) noch dieselbe? Wenn nicht, steht die neue schon da |
| `SENDET` | `null` oder `{lange}`. Solange gesetzt, ist alles gesperrt. Mit `lange` steht „Das dauert einen Moment.“ da |
| `nichtGespeichert([aktion, angabe])`, `frageGescheitert(frage, womit)` | „Nicht gespeichert“ ohne und nach einer Rückfrage |
| `schonDa(id)` | S3 bei `nummer_vergeben` und `gibt_es_schon`. Ohne `id` bei Notiz, Wert, Insulin und Pumpenuhr |
| `abgelehnt(neueDosis)` | S4, das Blatt bleibt offen |
| `nichtMehrSo()` | S5 bei `gibt_es_nicht` und `passt_nicht`, das Blatt geht zu |
| `zeichneBald()` | nach jedem Stand und jedem Zeitgeber. Wartet, solange sie schreibt (bis 0,3 Sekunden nach dem Verlassen) oder ein Finger auf dem Bildschirm liegt (höchstens 1 Sekunde). `zeichne()` malt sofort, das darf nur ein Tipp. Beide malen nur, was anders ist, und rufen danach `GEZEICHNET()`, auch wenn nichts zu tauschen war |
| `tippt()` | das Textfeld, in das sie gerade schreibt, sonst `null` |
| `neuVermessen()` | nach einer Größenänderung. Die Seite merkt sie selbst, wenn die App `#telefon` auf die sichtbare Höhe stellt (`visualViewport`) |
| `gesucht(gefunden, erst)` | die Suche nach dem Sensor ist zu Ende |
| `fertigGerechnet(eintrag, zahl)`, `deckeAuf()` | Loops Zahl ist da, der Balken deckt auf |

## Was nur die Brücke in `S` und `W` ablegt
Die Regeln lesen nichts davon, sie reichen es höchstens weiter (`start({ ...S })`).

| Feld | Wofür |
|---|---|
| `S.teile` | Nummern und Kennungen des offenen Blatts: `haupt`, `pumpe`, `umstand`, `lieblingsessen`. `fuer` sagt, zu welchem Blatt sie gehören. Gebucht ist verbraucht, sonst bleiben sie (Vertrag 3.1) |
| `S.bezug` | worauf sich das Blatt bezieht und was beim Öffnen galt (6.1) |
| `S.uhrAntwort` | wann sie gesagt hat, wie spät es an der Pumpe ist, und welcher Abstand das in diesem Moment war |
| `S.frage.auftrag` | bei „Nicht gespeichert“ ohne Rückfrage davor: der ganze Auftrag. „Nochmal speichern“ schickt ihn Zeichen für Zeichen |
| `W.offen` | was nach der Antwort offen sein wird. Seine Uhrzeiten laufen mit, solange sie wartet |

**Kurze Sperren und das Warten beim Zeichnen zählen mit `performance.now()`,** nie mit der Uhrzeit. Stellt sich die Uhr am iPhone zurück, wären die Knöpfe sonst eine Stunde lang taub.

## Tippen
Am iPhone zählt ein Klick nur, wenn beim Loslassen noch derselbe Knopf unter dem Finger liegt. Darum gilt:
- **Im selben Blatt wird kein Knopf ausgetauscht, den es danach noch gibt** (`ersetze` in `regeln.js`). Neu gemalt wird nur, was sich dazwischen ändert.
- **`BEIM_TIPPEN`** nennt alles, was bestimmt, wohin eine Ziffer geht und was sie heißt. Diese Knöpfe hören selbst auf die Finger, zählen in der Reihenfolge des Aufsetzens und auch dann, wenn die Seite gerade einen neuen Stand holt. **Kommt ein solcher Knopf dazu, gehört er in diese Liste,** sonst landet eine Ziffer im falschen Feld. In `probe/t8-jede-ziffer.mjs` steht dieselbe Liste noch einmal von Hand (`ZIELE`).
- `TASTEN_SOFORT = false` schaltet nur das eigene Hören ab. Dann zählen wieder die Klicks.
