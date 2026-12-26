# Datendatei der Testfassung, Format 1

Für die fertige App gilt Format 2, siehe ganz unten.

Eine JSON-Datei `loop-test-JJJJ-MM-TT.json` (UTF-8) mit dem **ganzen** Test, bei jedem Senden neu. Dazu immer `notizen-JJJJ-MM-TT.txt`: oben ihre Notizen, unten der Abschnitt „Technik“ mit den App-Starts, jeder Lücke über 16 Minuten aus `durchgaenge`, auch beim Sensorwechsel und immer ohne Grund („Lücke 03.02.2027, 02:10 bis 03:25, danach kannte Loop 9 Werte aus 2 Stunden“, über Mitternacht mit beiden Tagen, beim Senden noch offen: „Lücke seit 03.02.2027, 02:10, noch offen“), je Eintrag mit Grund `unklar` einer Zeile mit Uhrzeit, Nummer und Loops Fehlerart und einer Zeile, wenn Loops Datenbank neu angefangen hat („Loops Datenbank neu angefangen: 03.02.2027, 14:05 Uhr“). Alle immer mit Tag und Uhrzeit. Hat eine Notiz eine Art, steht sie in ihrer Kopfzeile: „Art: Sport“. Die zweite Zeile lautet genau `Erstellt: TT.MM.JJJJ, HH:MM Uhr`, daran erkennt der PC die neueste.
Diese Seite ist die Vorgabe für die App. Der Leser ist `app_daten.py`, die Vorlage schreibt dieselbe Datei (`datenDatei()` in `vorlage.html`).

**Regeln**
- Jede Zeit als Ortszeit mit Abstand zur Weltzeit und mit echten Sekunden auf drei Nachkommastellen: `2027-03-28T14:05:37.412+02:00`. Loop rechnet mit Bruchteilen von Sekunden. Fehlen sie, kommt der PC manchmal auf eine andere Zahl, wenn ein Sensorwert fast genau auf vollen 5 Minuten liegt. Zeiten ohne Nachkommastellen liest der PC weiterhin, meldet aber jedes Feld, in dem sie fehlen. Er meldet auch, wenn alles in Weltzeit steht oder eine ältere Datei dieselbe Zeit mit einem anderen Abstand nennt. Es gilt die Zeitzone, die das iPhone beim Eintragen (beim Zucker: beim Messen) hat, mit dem Abstand, der dort zur eingetragenen Zeit galt. Liegt die Zeit vor der Zeitumstellung, ist es der alte Abstand. Er wird mitgespeichert und beim Senden nie umgerechnet. Bei gleicher Zeit steht das Frühere in der Liste weiter vorne. So machen Zeitumstellung und Reisen nichts kaputt.
- Zucker immer in mg/dL, so wie ihn der Sensor liefert. Insulin in Einheiten, Essen in Gramm.
- Jedes Feld steht immer da, leer als `null`, eine leere Liste als `[]`. Swift lässt leere Felder von selbst weg, das muss man abstellen.
- `null` nur, wo es hier steht. Nie leer sind `pumpe.eingabe`, `pumpe.ende_eingabe` (wenn `ende` da ist und nicht gleich `geplant`), `loop.ie_genau`, `loop.begrenzt`, `loop.zucker_zeit` (außer beim Fingertest) und `verzoegert.geplant` zusammen mit `abgebrochen`. Das Programm meldet es sonst oben im Bericht.
- Ein fehlendes oder falsches Feld kostet höchstens den Eintrag, in dem es steht (`lesbar.py`). Er fehlt dann im Bericht und wird genannt, geraten wird nichts. Bei `weniger` und `mehr` darf `geplant` fehlen, wenn `ende` da ist: Dann rechnet der PC nur die Vorschläge nicht nach, die in dieser Zeit entstanden. Eine Pause erkennt er an `art`.
- `app.fassung`: im Prüfbau `Prüfbau`, in erfundenen Dateien `ERFUNDEN`. Beides sagt der Bericht dazu.
- Nichts wird überschrieben: Ein geänderter Eintrag behält den alten Stand in `frueher`. **`frueher` ist nach `bis` geordnet, das älteste zuerst.** Kommt ein älterer Stand erst später dazu, etwa beim App-Start, gehört er an seine Stelle und nicht ans Ende. Kein `bis` liegt vor `eingabe`. Gelöschte Einträge und Pumpenänderungen bleiben mit `geloescht` drin.
- `id` ist weltweit einmalig (UUID), nie eine laufende Nummer. Sonst merkt der PC nicht, wenn nach einer Neuinstallation etwas fehlt.
- Keine Namen, keine E-Mail, keine Geräte-Nummern.

| Feld | Inhalt |
|---|---|
| `format` | `1` |
| `app` | `{fassung, loop_version, bau, iphone, ios}` |
| `einheit` | immer `mg/dL` |
| `erstellt` | Zeit der Datei |
| `test_beginn` | Zeit der ersten Einrichtung |
| `zucker` | Liste `[zeit, mg/dL, art]`, ab Testbeginn, höchstens die letzten 120 Tage, älteres löscht die App; art = `s` Sensor, `k` Sensor nach einer Kalibrierung (Loops `isDisplayOnly`, zählt nicht für Trend und Rückschau, geht vor `tief` und `hoch`), `f` Fingertest (gelöscht: die Zeile fällt weg, Zeit und Wert bleiben nur in `loop.fingertest` eines alten Stands), `tief` (40) oder `hoch` (400), wenn der Sensor außerhalb des Messbereichs meldet |
| `eintraege` | siehe unten |
| `pumpe` | `{id, art: pausiert/weniger/mehr, beginn, ende, ende_eingabe, geplant, rate, prozent, eingabe, geloescht}`. `ende` ist das echte Ende. Läuft Weniger oder Mehr von selbst aus, ist `ende` = `geplant`, auch solange es noch läuft. `null` gibt es nur bei einer offenen Pause. `ende_eingabe` = wann sie das Ende eingetragen hat, `null`, wenn es von selbst ausläuft oder noch offen ist. Löst eine neue Umstellung die alte ab, ist es die `eingabe` der neuen, außer sie hatte das Ende schon selbst eingetragen. `geplant` ist das Ende, das beim Eintragen feststand (`null` bei einer Pause). Genau eines von `rate` (IE/h) und `prozent` ist gefüllt, bei einer Pause keines. `prozent` = um wie viel weniger oder mehr, 30 heißt 70 % oder 130 % der normalen Rate, an der Pumpe höchstens bis zur maximalen Basalrate. Gelöschte Umstellungen lösen nichts ab: Danach gilt für die alte wieder ihr eigenes Ende |
| `werte` | `{name, ab, eingabe, zeilen}`, jede Änderung ein neuer Eintrag, der erste gilt ab Testbeginn. `ab` = gilt seit, `eingabe` = wann eingetragen. Es zählt der zuletzt eingetragene, der zu dieser Zeit schon gilt, bei gleicher Minute der spätere in der Liste. Zeilen `["06:00", 0.95]`, beim Korrekturbereich `["06:00", von, bis]`. Zuckerwerte in mg/dL. Jeder Plan beginnt mit `00:00`, keine Uhrzeit doppelt. Einzelwerte (Sicherheitsgrenze, Maximaler Bolus, Maximale Basalrate) haben genau eine Zeile: `[["00:00", 10]]` |
| `insulin` | `{name, ab, eingabe}`, name = `NovoRapid`, `Humalog`, `Apidra`, `Fiasp` oder `Lyumjev` |
| `pumpenuhr` | `{abstand, ab, eingabe}`, abstand = Uhr der Pumpe minus Weltzeit in Minuten, der erste gilt ab Testbeginn. Über 14 Stunden zieht der PC einen Tag ab, es ist dieselbe Uhrzeit |
| `durchgaenge` | siehe unten. Eine Zeile je Durchgang von Loop, nur aufgeschrieben, nirgends angezeigt |
| `umstaende` | siehe unten. Sport, krank und so weiter, freiwillig |
| `tage` | `{datum, besonders: true}`, `datum` ohne Uhrzeit als JJJJ-MM-TT, der Tag, unter dem der Verlauf die Einträge zeigt, also nach dem gespeicherten Abstand und nie umgerechnet |

**Eintrag:** `id`, `art` (`mahlzeit`, `korrektur`, `nur_essen`), `zeit` (Dosis, bei `nur_essen` das Essen), `eingabe` (wann sie ihn zum ersten Mal eingetragen hat, bleibt bei jeder Änderung stehen, wann geändert wurde, steht in `frueher.bis`), `gramm`, `essen_zeit`, `tempo` (`schnell`, `normal`, `langsam`), `gegen_unterzucker`, `dosis`, `womit` (`pumpe`, `pen`), `verzoegert` (`null` oder `{spaeter, dauer_h, abgebrochen, geplant}`; nach einem Abbruch ist `dosis` die wirklich abgegebene Menge, ebenso `spaeter` und `dauer_h` die echten Werte, `geplant` = `{dosis, spaeter, dauer_h}` von vorher), `loop` (siehe unten oder `null`), `ohne_vergleich` (Grund, wenn `loop` `null` ist), `bewertungen` (`[{zeit, note}]`, `note` = `zu wenig`, `passend` oder `zu viel`, gemeint ist Loops Vorschlag, nicht ihre Dosis, die letzte gilt, `note: null` heißt zurückgenommen oder mit dem Vergleich entfallen, etwa weil der Eintrag geändert wurde. Die Liste wird nie kürzer), `frueher` (`[{bis, stand}]`, `stand` ist der ganze Eintrag, wie er bis dahin aussah), `geloescht` (Zeit oder `null`).

**loop:** `{ie, ie_genau, begrenzt, null_grund, berechnet, zucker, zucker_zeit, insulin_aktiv, essen_aktiv, fingertest}`. `zucker` ist der Wert, von dem Loop ausging, `zucker_zeit` die Messzeit des letzten Sensorwerts, den Loop beim Rechnen kannte (`null` bei Fingertest). Ein nachgelieferter Wert ändert daran nichts. `fingertest` ist `[zeit, mg/dL]` des benutzten Werts, sonst `null`. `ie` ist auf 0,05 abgerundet wie angezeigt, `ie_genau` ungerundet, `berechnet` die Zeit der Rechnung. Der PC rechnet mit genau dem nach, was die App zu dieser Zeit wusste.
`null_grund` nur bei 0 IE: `tief` (fiele unter die Sicherheitsgrenze), `unter_bereich` (endet unter dem Korrekturbereich), `bereich` (endet nicht darüber), `klein` (weniger als 0,05 IE nötig).

**ohne_vergleich:** `nachtrag` (mehr als 15 Minuten her), `verz`, `geaendert`, `finger` (Fingertest gelöscht), `alt`, `keinsensor`, `lernt` (erste 24 Stunden), `unklar` (Loop konnte nicht rechnen).

**Durchgang:** `[zeit, zucker_zeit, grund, rate, dauer, ende, tief, insulin_aktiv, essen_aktiv, bekannt]`, immer zehn Stellen. Alles kommt fertig aus Loops eigener Aufzeichnung (`StoredDosingDecision`), nur die mit dem Grund `loop`. Die App rechnet nichts dazu.

| Stelle | Inhalt | Bei Loop | Leer (`null`), wenn |
|---|---|---|---|
| `zeit` | wann Loop gerechnet hat, der Abstand zur Weltzeit aus `controllerTimeZone` | `date` | nie |
| `zucker_zeit` | Messzeit des letzten Sensorwerts, den Loop da kannte, geschrieben wie in `zucker` | letzter Punkt in `historicalGlucose` | Loop kannte keinen Wert aus den letzten 2 Stunden, weiter zurück reicht das Feld nicht |
| `grund` | warum es keine Empfehlung gibt. Loops Name, bei `missingDataError` und `configurationError` mit Doppelpunkt und Einzelheit: `glucoseTooOld`, `missingDataError:glucose`, `configurationError:basalRateSchedule` | der **erste** in `errors` (Loop schreibt ihn doppelt hinein), sonst `bolusInProgress` aus `warnings`. Andere Warnungen halten Loop nicht auf und stehen hier nicht | alles gut |
| `rate`, `dauer` | was die Automatik jetzt eingestellt hätte: IE/h auf 4 Stellen und Minuten | `automaticDoseRecommendation.basalAdjustment` | mit `grund`. **Ohne `grund` heißt leer: Was gerade läuft, passt.** `0` und `30` heißt kein Basalinsulin, `0` und `0` heißt zurück zum normalen Plan. **`rate` kann unter 0 liegen,** wenn viel Insulin aktiv ist: Ohne Pumpe rundet Loop nicht (DeviceDataManager.swift:1419). Die App schreibt die Zahl so auf, das Programm zählt sie als 0, denn mit Pod macht Loop daraus 0 (OmniPumpManager.swift:2452) |
| `ende`, `tief` | letzter und tiefster Punkt der Vorhersage, mg/dL auf 1 Stelle | `predictedGlucose` | mit `grund`, außer bei `bolusInProgress` |
| `insulin_aktiv` | IE auf 3 Stellen, der größere der zwei Nachbarwerte im 5-Minuten-Raster | `insulinOnBoard` | `missingDataError:glucose`, oder Loop konnte es nicht lesen |
| `essen_aktiv` | Gramm auf 1 Stelle, ohne Essen `0` | `carbsOnBoard` | wie bei `insulin_aktiv` |
| `bekannt` | wie viele Zuckerwerte aus den 2 Stunden vor `zeit` Loop da kannte. Fehlen welche, die in `zucker` stehen, kamen sie erst später nach | Anzahl der Punkte in `historicalGlucose` | wie bei `zucker_zeit` |

- **Eine Lücke steht nicht als Fehler da, sondern als fehlende Zeile.** Loop rechnet nur, wenn ein neuer Wert ankommt und der letzte Anstoß mehr als 4,2 Minuten her ist (DeviceDataManager.swift, `cgmManager(_:hasNew:)`), dazu beim App-Start. Kommt nichts an, rechnet es nicht. Auch nachgelieferte Werte stoßen keinen eigenen Durchgang an, man sieht sie erst am nächsten. **Als Funklücke zählt der PC, wenn zwischen zwei Zeilen mit neuem Zuckerwert mehr als 16 Minuten liegen,** also ab drei fehlenden Werten. Bei zweien sind es 15 Minuten und ein paar Sekunden, das zählt noch nicht. Auch die Zeit vom Testbeginn bis zur ersten Zeile zählt, und eine Lücke, die bis zu `erstellt` reicht. Kamen aus dieser Zeit auch später keine Werte, zählt der PC sie getrennt und nennt sie nicht Funklücke: Dann fehlt die Zeit auch in `zucker`, nach einer Funklücke kommen die Werte nach. Der Grund kann ein Sensorwechsel sein, oder die App lief nicht. Das sieht in der Datei gleich aus, Genaueres sagen nur das Startprotokoll und Clarity. (Davon getrennt: Für Loop ist ein Wert nach 15 Minuten zu alt.)
- **Ein Durchgang ohne neuen Zuckerwert zählt nicht:** Er hat dieselbe `zucker_zeit` wie die Zeile davor. In der Testfassung kommt das praktisch nur nach einem App-Start oder nach „Neu suchen“ vor. Loop rechnet dann neu, bei einem Wert über 15 Minuten mit dem Grund `glucoseTooOld`. In der fertigen App kann auch die Pumpe einen Durchgang anstoßen, dann wiederholt Loop die alte Empfehlung mit neuer `zeit` und ohne `grund`. Die App schreibt solche Zeilen trotzdem auf, der PC übergeht sie. Zwei Angaben daraus zählen: `zeit` für den Abstand zum nächsten Durchgang, und `zeit` und `bekannt` für einen Vorschlag kurz danach, denn nach einem App-Start rechnet Loop den Trend neu, nach „Neu suchen“ behält es den alten. Der PC nimmt den, mit dem Loops Zahl herauskommt. Was er tut, wenn sich etwas nicht sicher sagen lässt, steht in LIESMICH.md, „Was der PC nicht sicher wissen kann“.
- **Doppelte:** `zeit` ist die Kennung. Holt die App nach einem Absturz etwas noch einmal, steht dieselbe Zeile zweimal da, der PC nimmt eine. Darum dieselbe Funktion für die Zeit nehmen und den Abstand aus der Aufzeichnung, nicht den vom Moment des Abholens.
- **Ablage in der App:** je Tag eine eigene Datei, an die nur angehängt wird. Fehlt nach einem Absturz das Zeilenende, schreibt die App zuerst eines. Unlesbare Zeilen lässt sie beim Lesen weg, egal wo sie stehen. Abholen nach jedem `.loopFinished` und beim App-Start mit der gemerkten Nummer (`QueryAnchor`), denn Loop löscht nach 7 Tagen. `LoopCompleted` kommt bei einem Fehler nicht.
- **„Neu seitdem“:** `durchgaenge` zählen dort so wenig wie Sensorwerte. Sonst wäre „Letzte Datei senden“ nach 5 Minuten wieder offen. `umstaende` zählen mit.
- In der Testfassung kennt Loop eine Dosis erst, wenn sie eingetragen ist, und rechnet mit den Höchstwerten der Pumpe. `rate` ist hier nur die Probe, ob der PC die Automatik richtig nachrechnet, und gehört in keinen Bericht. Läuft gerade „Mehr“, kann in `ende` und `tief` der Rest davon stecken oder nicht, das hängt bei Loop vom Zufall ab.

**Umstand:** `{id, art, beginn, ende, eingabe, geloescht}`

- `art`: `sport`, `krank`, `auswaerts` (auswärts gegessen), `periode`, `stress`, `alkohol`, `eigene`, `schwer` (schweres Ereignis, sie hat Hilfe von anderen gebraucht), `pod` (Pod gewechselt, das steht im Export der Pumpe nicht).
- `ende` ist `null`, wenn sie keines eingetragen hat. Bei `krank` heißt das: Es dauert noch an, oder sie hat das Ende vergessen. Es gilt dann bis zum Senden, und der PC schreibt „ohne Ende“ dazu. Bei `schwer` und `pod` ist es immer `null`, das sind Zeitpunkte.
- **Nur das erste Ende ergänzt die Zeile.** Jede spätere Änderung, auch nur am Ende, setzt bei der alten Zeile `geloescht` und legt eine neue mit eigener `id` an, `eingabe` ist dann die Zeit der Änderung. Sonst wäre das alte Ende still weg. Hat eine Kennung in einer neueren Datei eine andere Art, einen anderen Beginn oder ein anderes Ende, meldet der PC das.
- **`umstaende` nimmt nichts aus der Wertung, das macht nur `tage`.** Ein Tag mit `krank` zählt also mit, solange sie ihn nicht als besonderen Tag markiert.
- Freier Text steht nie hier, sondern in der Notizen-Datei. Bei `eigene` steht also nur, dass etwas war.

**Ältere Dateien** kennen `durchgaenge` und `umstaende` noch nicht. Der PC liest sie weiter und sagt oben im Bericht, dass die Listen fehlen. Steht eine der Listen da, muss sie eine Liste sein, leer als `[]`.

Werte-Namen: `Basalrate`, `Kohlenhydrate zu Insulin`, `Korrekturfaktor`, `Korrekturbereich`, `Sicherheitsgrenze`, `Maximaler Bolus`, `Maximale Basalrate`.

## Beispiel

```json
"durchgaenge": [["2027-02-03T12:25:06.318+01:00", "2027-02-03T12:25:01.112+01:00", null, 0.4512, 30, 104.2, 71.8, 1.35, 0, 24],
                ["2027-02-03T12:30:05.927+01:00", "2027-02-03T12:30:01.087+01:00", null, null, null, 131.6, 118.4, 1.302, 0, 24],
                ["2027-02-03T15:10:44.204+01:00", null, "missingDataError:glucose", null, null, null, null, null, null, null]],
"umstaende": [{"id": "9C1E…", "art": "sport", "beginn": "2027-02-03T17:00:00.000+01:00", "ende": "2027-02-03T18:15:00.000+01:00", "eingabe": "2027-02-03T18:20:31.550+01:00", "geloescht": null}]
```

```json
{"id": "5F0C3B1E-7A52-4C0B-9A57-0D1E5B7C2A11", "art": "mahlzeit", "zeit": "2027-02-03T12:30:12.412+01:00", "eingabe": "2027-02-03T12:33:40.285+01:00",
 "gramm": 60, "essen_zeit": "2027-02-03T12:45:12.412+01:00", "tempo": "langsam", "gegen_unterzucker": false, "dosis": 3.7, "womit": "pumpe",
 "verzoegert": {"spaeter": 0.7, "dauer_h": 0.5, "abgebrochen": "2027-02-03T13:00:12.412+01:00", "geplant": {"dosis": 6.0, "spaeter": 3.0, "dauer_h": 2}},
 "loop": null, "ohne_vergleich": "verz", "bewertungen": [], "geloescht": null,
 "frueher": [{"bis": "2027-02-03T13:01:05.061+01:00", "stand": {"…": "der ganze Eintrag, wie er bis dahin aussah"}}]}
```
Bei einer Korrektur sind `gramm`, `essen_zeit` und `tempo` `null`, bei `nur_essen` sind es `dosis`, `womit`, `verzoegert`, `loop` und `ohne_vergleich`.

```json
{"id": "A1D2…", "art": "weniger", "beginn": "2027-02-03T16:00:00.000+01:00", "ende": "2027-02-03T17:10:00.000+01:00", "ende_eingabe": "2027-02-03T17:12:30.507+01:00",
 "geplant": "2027-02-03T18:00:00.000+01:00", "rate": null, "prozent": 30, "eingabe": "2027-02-03T16:02:11.118+01:00", "geloescht": null}
```
30 % weniger, geplant bis 18:00, vorzeitig um 17:10 beendet, das hat sie um 17:12 eingetragen.

# Format 2, die fertige App

**Stand: festgelegt, noch nicht gebaut.** Das Programm lehnt eine solche Datei bis dahin ab. Diese Feldliste gilt, was die App dafür tun muss, steht im Bauplan, F21 und F27. Alles aus Format 1 gilt weiter, gleiche Dinge heißen gleich. Hier steht nur, was anders ist.

**Der große Unterschied:** In Format 1 trägt sie alles von Hand ein. In Format 2 kommen Insulin, Pausen und Pod-Wechsel von der Pumpe, und sie hat Loops Vorschlag vor der Dosis gesehen.

| Feld | Anders als in Format 1 |
|---|---|
| `format` | `2` |
| `von`, `bis` | der Zeitraum, den sie gewählt hat, als JJJJ-MM-TT ohne Uhrzeit, beide Tage zählen ganz mit. `bis` ist höchstens gestern |
| `test_beginn` | der erste Tag der Kopie, meist lange vor `von` |
| **Vorlauf:** `zucker`, `eintraege`, `pumpe`, `werte`, `insulin`, `pumpenuhr`, `durchgaenge` | **beginnen zwei Tage vor `von`,** denn Loop rechnet mit dem Insulin der letzten 16 und dem Zucker der letzten 24 Stunden. Bei `werte`, `insulin` und `pumpenuhr` kommt der letzte Stand davor dazu. Der Bericht zeigt nur `von` bis `bis` |
| **Kein Vorlauf:** `umstaende`, `stoerungen` | **beginnen erst an `von`.** Zum Rechnen braucht sie niemand, und Umstände sind privat. Ein Pod-Wechsel im Vorlauf (Art `pod`) fehlt damit auch, die Zeit ohne Pod steht aber als Pause in `pumpe` |
| `zucker`, `insulin`, `pumpenuhr` | gleich |
| `eintraege` | `dosis` ist die wirklich abgegebene Menge, bei einem abgebrochenen Bolus also weniger als bestellt. Neu `bestellt` (IE, die sie gewählt hat, `0`, wenn sie beim Essen keinen Bolus wollte) und `automatisch` (`true` von der Automatik, `false` von ihr). `loop` ist der Vorschlag, den sie **vorher** gesehen hat, bei `nur_essen` mit `bestellt` 0 steht er auch da. `loop.ie_genau` und `loop.begrenzt` sind `null`, Loop gibt nur die abgerundete Menge heraus. `ohne_vergleich` ist `pen` oder `kein_vorschlag`. `gegen_unterzucker` und `verzoegert` sind `null`, `bewertungen` ist `[]`. `frueher` und `geloescht` wie in Format 1, nichts geht verloren |
| `pumpe` | `art` kennt zusätzlich `gleich` (genau der Plan). Neu `automatisch` (bei einer Pause `null`, das lässt der Pod-Teil offen) und `abgegeben` (IE in dieser Zeit, `null`, solange es läuft). `prozent` ist immer `null`, die Pumpe meldet IE/h |
| `werte` | neu `stand` (Loops Kennung). **Zu jeder Kennung in `durchgaenge` gibt es hier einen Stand.** Neue Namen, siehe unten |
| `durchgaenge` | 16 Stellen: die zehn aus Format 1, dahinter die sechs unten. `rate` ist hier schon auf die Schritte der Pumpe abgerundet und nie unter 0 |
| `umstaende` | nur mit ihrem Häkchen. Die Art `pod` ist immer dabei und kommt von der Pumpe |
| `umstaende_dabei` | `true` oder `false`, ob das Häkchen gesetzt war. Sonst sähe „nicht angehakt“ aus wie „nichts gewesen“ |
| `stoerungen` | neu, siehe unten |
| `tage` | immer `[]` |

**Neue Namen bei `werte`:** `Automatik` `[["00:00", true]]`, `Abgabeart` `[["00:00", "basal"]]` oder `"bolus"`, `Vor dem Essen` `[["00:00", von, bis]]` oder `[]`, wenn nicht eingestellt, `Voreinstellungen` als Liste `{kennung, bedarf, von, bis}`. `bedarf` ist der Insulinbedarf in Prozent, `von` und `bis` das Ziel in mg/dL, `null`, wenn sie daran nichts ändert. **Nie der Name,** der ist freier Text von ihr.

**Die sechs Stellen hinter den zehn:**

| Nr. | Name | Inhalt |
|---|---|---|
| 11 | `vorhersage` | alle Punkte von Loops Vorhersage, mg/dL auf 1 Stelle. Der erste gilt zur `zucker_zeit`, die weiteren stehen auf vollen 5 Minuten danach. Der letzte ist `ende`, der kleinste `tief` |
| 12 | `stand` | Kennung der Werte, die da galten, dieselbe wie `werte.stand` |
| 13 | `voreinstellung` | **eine Liste,** `[]`, wenn keine läuft: `{kennung, bedarf, von, bis, beginn, ende}`, `ende` `null` heißt ohne Ende. „Vor dem Essen“ hat die Kennung `vor_dem_essen` und den Bedarf `null`. **Es kann zugleich mit einer Voreinstellung laufen,** dann gilt sein Ziel und der Bedarf der Voreinstellung (LoopSettings.swift:120-134). Loops Aufzeichnung nennt „Vor dem Essen“ nicht (LoopDataManager.swift:969), es kommt aus dem Stand mit derselben Kennung. Eine erst geplante Voreinstellung steht dort schon, hier erst ab ihrem Beginn |
| 14 | `pumpe` | **eine Liste** fester Wörter, `[]` heißt, sie läuft normal: `steht`, `rate` (von Hand geändert), `bolus` (läuft gerade), `unklar` (Befehl unklar), `kein_pod`. Mehrere zugleich gehen. Ohne aktiven Pod meldet Loop „läuft“ (OmniPumpManager.swift:623-627), darum das eigene Wort |
| 15 | `frage_offen` | `true`, wenn die Frage zum Insulin offen war (F8) |
| 16 | `bolus` | IE bei der Abgabeart „Automatischer Bolus“, sonst `null` |

Steht die Pumpe, fehlt der Pod, ist ein Befehl unklar oder die Frage offen, hätte die Automatik nichts getan, **die Empfehlung steht trotzdem da.**

**Störung:** `{id, art, beginn, ende, quelle}`, nie der Text der Meldung. `ende` ist `null`, solange sie andauert. Eine, die an `von` noch andauert, kommt mit ihrem echten Beginn mit.
- `quelle` `loop` (Loops eigene Meldungen): `pod_ausfall`, `pod_alarm`, `bluetooth_aus`, `absturz`.
- `quelle` `app` (unsere): `bolus_abgelehnt`, `befehl_unklar`, `falsche_pause`, `plan_unklar`, `pod_gibt_nichts`.
- „Pumpe steht“ gehört nicht dazu, das ist schon eine Pause in `pumpe`.

**Die zweite Datei** enthält die Notizen mit Text und die Pod-Stellen, jedes nur mit seinem Häkchen und erst ab `von`. In der Datendatei gibt es dafür kein Feld. Sind beide Häkchen aus, gibt es keine zweite Datei.

**Zwei Dateien vergleichen:** Format 1 enthält immer alles, Format 2 nur den gewählten Zeitraum. Der PC meldet Fehlendes darum nur in der Zeit, die beide haben, und Umstände nur, wenn sie bei beiden angehakt waren.
