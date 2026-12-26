# Die App-Seite am PC prüfen

Die echte Seite aus `bau/seite/app/` läuft in einem Chrome ohne Fenster. Statt der App antwortet `kern_ersatz.py`, dahinter steckt das Modell aus `bau/beispiele`. Vorher immer `node ../bauen.mjs`.

| Aufruf | Prüft |
|---|---|
| `node t1-stoerungen.mjs [Fall]` | jede Störung aus Abschnitt 7 des Vertrags: Antwort spät, doppelt, gar nicht, Neuladen an jeder Stelle, Schreibfehler, veralteter Stand, falscher Stand, Mitternacht, eigener Fehler |
| `node t2-auftraege.mjs [Fall]` | jeden Auftrag aus Abschnitt 3 mit seinem genauen Inhalt, dazu Einrichtung, Senden, Suche, Foto |
| `node t3-zahl-zuerst-die-dosis.mjs` | **Loops Zahl nie vor der eigenen Dosis.** Liest jede Nachricht, jedes Bild und alles mit, was die Seite sich merkt |
| `node t4-zeichnen-und-reisen.mjs [Fall]` | Finger auf dem Knopf, Textfeld, jeder Zuckerzustand, Reisen, Zeitumstellung |
| `node t5-sicherung-und-tempo.mjs [Fall]` | was der Kern beim Laden mitgibt: schon Erledigtes, Unvollständiges, Verschwundenes (6.3). Dazu, ob sie nach 90 Tagen noch schnell ist |
| `node t6-zufall.mjs [Startzahl] [Schritte]` | freier Zufall: Tipps, dazwischen vergeht Zeit, sie reist, das Speichern scheitert, Nachrichten gehen verloren, die Seite wird neu geladen. Der Kern darf nie etwas ablehnen, das die Seite selbst hätte sperren müssen. `LAUT=1` davor zeigt jeden Schritt |
| `node t7-nochmal-speichern.mjs [Fall] [--saat=1] [--ketten=3]` | 22 Arten zu speichern, davor eine zufällige Kette aus Fehlschlägen. Im Protokoll muss Feld für Feld stehen, was sie zuerst bestätigt hat. **Das Soll steht von Hand im Test** |
| `node t8-jede-ziffer.mjs [Fall]` | jede Ziffer steht dort, wo sie hingetippt wurde: echte Berührungen, bis zu drei Finger zugleich, alter Stand, laufendes Holen, Mitternacht. Zweimal, nur mit Klicks und mit Tasten, die selbst hören (`TASTEN_SOFORT`). `SAAT=7` nimmt andere Zufallsfolgen, `LAUT=1` zeigt jeden Tipp |
| `node mutanten.mjs [Teil des Namens]` | baut absichtliche Fehler in die Brücke ein, jeder muss auffallen |

## Derselbe Klickweg am PC und über die Brücke
1. `bash aufnehmen.sh <Ordner>` nimmt `wege` und `neues` auf, mit Dateinamen dahinter auch Rundenbeweise. `node pc-zufall.mjs <Datei> <Startzahl> <Wege> <Klicks>` nimmt zufällige auf.
2. `node nachspielen.mjs <Ordner>` spielt sie über die Brücke nach. Nach jedem Klick muss derselbe Text dastehen. Mit `--neustart=3` wird die Seite dabei ungefähr nach jedem dritten Klick weggeworfen und neu geladen.

Was anders sein darf, steht oben in `nachspielen.mjs`: „Neu seitdem“ und Nachkommastellen („0,9“ getippt heißt über die Brücke „0,90“).

## Gegen den echten Kern aus Swift
`bash swift.sh t1-stoerungen.mjs [Fall]` führt jede Prüfung `t1` bis `t7` gegen ihn aus. Dahinter läuft derselbe `kern_ersatz.py` in Ubuntu, mit dem Schalter `--swift`: Er nimmt `SwiftKern` aus `bau/kern/anschluss.py` statt des Modells. Zuerst `bash swift.sh bauen`: Das baut den jetzigen Stand von `bau/kern` nach `/root/kern-bau-seite`, getrennt vom Ordner des Swift-Helfers. **Nach jeder Änderung am Kern neu bauen, sonst läuft die Prüfung gegen den alten.** `BAU=<Ordner>` nennt einen anderen Ordner, `UBUNTU=<Name>` eine andere Installation. Auch `nachspielen.mjs` geht. **Aufnahmen immer frisch machen:** Aus einer älteren Seite, oder aus der Zeit vor dem Feld `meldung`, meldet es Unterschiede, die keine sind.

## Noch ein anderer Kern
`KERN='["/pfad/zum/programm","schalter"]'` nimmt statt `kern_ersatz.py` ein ganz eigenes Programm. Es liest je Zeile einen Befehl als JSON und antwortet mit genau einer Zeile:

| Befehl | Bedeutung |
|---|---|
| `{"tu":"neu","lage":"normal"}` | frischer Kern. Statt `lage` auch `protokoll`, `eigenes`, `umgebung`, oder `leer` für den ersten Start. `zusatz` ist die gespielte Welt vom PC (nur fürs Nachspielen) |
| `{"tu":"empfange","text":"…"}` | eine Nachricht der Seite, genau wie sie hinübergeht |
| `zeit` (`ms`), `zone`, `minute`, `rueckkehr`, `zucker`, `schicke` (`anlass`, `ereignis`), `loop` (`ie`), `gesendet`, `umgebung` | was iOS, Sensor und Loop tun |
| `scheitert` (`datei`, `mal`), `gesperrt` (`dateien`), `neustart` | Störungen der Platte |
| `platte` | gibt zurück, was gespeichert ist |

In jeder Antwort steht `an_seite`: alle Stände als Text, in ihrer Reihenfolge.

`APP_SEITE=<Ordner>` prüft eine andere Seite, `CHROME=<Pfad>` nimmt ein anderes Chrome.
