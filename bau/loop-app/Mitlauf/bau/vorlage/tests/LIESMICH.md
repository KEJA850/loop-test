# Prüfungen der Vorlage
`node alle.mjs` startet alles (2 bis 3 Minuten). Einzelne Teile: `node alle.mjs ../vorlage.html wege,neues` mit `wege`, `neues`, `aussen`, `foto`, `runden`, `frueher`, `daten`, `trennung`. Braucht Node und Chrome, kein Internet.

- **wege, neues, aussen, foto:** feste Klickwege
- **runden:** Beweise aus den Prüfrunden (`node runden.mjs`, nur ein Drittel: `node runden.mjs ../vorlage.html 0 3`)
- **daten:** klickt zufällig, schreibt die Datendatei und liest sie mit dem Auswertungsprogramm. Jede Angabe muss gleich herauskommen (`node daten.mjs`, braucht Python)
- **daten, anderes PC-Programm:** `node daten.mjs ../vorlage.html <Ordner loop-auswertung>`. Kennt es `durchgaenge` und `umstaende` noch nicht, werden die zwei Listen vorher herausgenommen, sonst mitgeprüft
- **runde16/tag/a1-ankuendigung-stimmt.mjs:** Zufallsprobe, ob alles so dasteht, wie die Rückfrage es ankündigt, für jede Antwort. Länger: `node a1-ankuendigung-stimmt.mjs ../../../vorlage.html 5 1500` (Startzahl, Läufe)
- **runde16/notiz:** Tabelle zur Notiz mit Art, ihre Regeln, Loops Durchgänge in der Datei
- **Die Vorlage wird gebaut:** Sie entsteht aus `bau/seite` (`node bau/seite/bauen.mjs`). Nie `vorlage.html` selbst ändern
- **trennung:** `node trennung.mjs`, ohne Browser. Passt die Vorlage zu den Teilen, steckt in `regeln.js` nichts Gespieltes, und schlägt das Prüfskript bei 23 absichtlichen Fehlern an
- **Sommerzeit:** `ABSTAND=120` davor stellt das iPhone der Vorlage auf Sommerzeit, für jede Prüfung hier. Ohne Angabe gilt 60. Die Prüfungen holen sich beides aus `IPH`, `IPHPLUS` und `ZONE` (`beweise/helfer.js`), eine feste 60 bei der Uhr gehört in keine Prüfung
- **Zeiten:** Einträge und Notizen haben `zeit`, Minuten seit `NULLPUNKT`. Am PC ist das 0 Uhr am 23.12.2026, gestern ist also negativ. `uhrGeht(neu)` lässt die Uhr weiterlaufen
- **Loop rechnet:** Die Prüfungen setzen `RECHENZEIT = 0`, dann ist Loops Zahl sofort da. Mit `null` kommt sie erst bei `loopFertig()`
- **runde24:** `nachtrag` vier Punkte aus Fassung 3 des Vertrags und was über die Brücke auffiel, dazu `a5` Uhrzeit nach gelöschtem Text, `a6` eine unfertige Zahl geht beim erneuten Antippen weiter (jedes Feld mit Ziffern), `a7` TIEF und HOCH bei ausgeschaltetem Bluetooth. `finger` jede Ziffer zählt genau einmal und steht dort, wo sie hingetippt wurde. Mit echten Berührungen und der Regel des iPhones (`iphone.js`: Ein Klick zählt nur, wenn noch derselbe Knopf unter dem Finger liegt). `schrift` jede Ansicht mit einer 15 % breiteren Schrift, denn am iPhone und auf GitHub ist sie anders breit als am PC (`BREITER=1.2` nimmt mehr, `ALLE=1` zeigt alle Mängel). `notiz` ein Ende nie vor dem Beginn (mit Zufall), Nummern nie doppelt
- **Langsamer oder voller Rechner:** Ein einzelner Beweis hat 120 Sekunden, `SEKUNDEN=300` davor gibt ihm mehr. Dauert er länger, steht „abgebrochen nach … Sekunden“ da. `GRENZE=1800 node alle.mjs …` gibt den Prüfrunden 30 Minuten statt 400 Sekunden. Laufen nicht alle, ist das Ergebnis rot
- **Chrome an einem anderen Ort:** `CHROME=/usr/bin/google-chrome node alle.mjs …`, weitere Schalter in `CHROME_ARGS` (bei GitHub meist `--no-sandbox`). Ohne Angabe gilt der Ort auf diesem PC
- **Die Seite für die App** prüft `bau/seite/probe` (LIESMICH.md dort)
- **runde23 (nur die Seite):** `zeichnen` gemalt wird nur, was anders ist, und nie unter dem Finger oder beim Schreiben. `zucker` Alter und Zukunft, jeder Zustand auf jedem Bildschirm (9.744 Bilder). `stile` Verhalten wie eine App. `reise` Zeiten bleiben in ihrer Zeitzone, dazu eine Zufallsprobe (`node a2-zufall-auf-reisen.mjs ../../../vorlage.html 9 160`, Startzahl und Folgen)
- **beweise/wie-neu.js:** `wieNeu()` vergleicht den Bildschirm mit einem ganz neu gemalten Bild. Der Zufallsklicker ruft es nach jedem Klick
- **runde22 (Bau):** `zeit` alte Einträge, nächster Tag, Zeitumstellung, Reise, offene Blätter. `loop` die drei Zustände. `saetze` offene Rückfrage und die neuen Sätze. `umwelt` mehrere Lagen zugleich, Lücken in der Kurve, „Wirkt noch“ unter null. `schrift` jeder Bildschirm in jeder Schriftgröße des iPhones, am kleinen (320 × 568) und am normalen, auch mit offener Tastatur. Andere Stufen: `STUFEN=33,47`, alle Mängel statt der ersten: `ALLE=1`
- **runde21/tag:** Passen mehrere Essen mit gleich vielen Gramm, nennt „War es dasselbe Essen?“ das zeitlich nächste und ein zweites dazu. In jeder Reihenfolge gleich, und der Rat stimmt für beide
- **runde20/grenzen/a1 bis a3:** An jeder Grenze steht, was sie dann tun soll, und einen Schritt davor nicht. Dazu die Alltagsfälle bis in die Datei und die zwei Lagen „Protokoll nicht lesbar“. Die Tabellen dazu: `kontrolle/arbeit20/grenzen.md`
- **daten.mjs in Teilen:** `TEIL=0/3 node daten.mjs ../vorlage.html`, dann `1/3` und `2/3`
- **runde18/tag/a1 bis a5 (Kern in `was-wirklich-gilt.mjs`):** alle Reihenfolgen von drei Dingen und zufällige Lagen. Was gilt, rechnet der Test selbst aus den Einträgen, ohne eine Funktion der App. Jeder Satz und jede Uhrzeit in Rückfrage, Fenster, Eintrag, Löschfrage und im Blatt „Vorzeitig abgebrochen“ muss dazu passen
- **runde18/tag/b7-wortlaut.mjs:** der genaue Wortlaut der Sätze zum Podwechsel
- **fort.mjs:** Rundenbeweise schonend mit einem Chrome, in Stücken unter einer Minute. `node fort.mjs ../vorlage.html stand.json`, so oft aufrufen, bis alle durch sind
- **runde17/tag/a2-neunzig-tage.mjs:** misst jede Rückfrage mit 90 Tagen Einträgen, Grenze eine halbe Sekunde
- **runde17/tag/a3-merken-aendert-keinen-text.mjs:** dieselben Texte mit und ohne Merken in zufälligen Lagen (`welt.js`). Mehr Lagen: Startzahl und Anzahl anhängen
- **runde17/rand/b2-zahlen-fuer-den-plan.mjs:** zählt Aktionen, Blätter und Lagen für T18a
- **AB:** `AB=201 node mutanten-runden.mjs 0 1 schnell` nimmt nur die absichtlichen Fehler ab dieser Nummer
- **mutanten:** `node mutanten.mjs` baut 34 absichtliche Fehler ein, jeder muss auffallen (rund 1 Minute). In Teilen: `node mutanten.mjs 0 6`. `node mutanten-runden.mjs 0 6` macht dasselbe für die Neuerungen ab Runde 10, in Sechsteln (je rund 2 bis 3 Minuten)
- **schnell:** `node mutanten-runden.mjs 0 4 schnell` lässt den Vorlauf weg, nur wenn `runden.mjs` gerade ganz grün war
- **Prozent:** „In Prozent eingestellt“ ist bei neuen Einträgen an. Die Testhilfe `k("pumpe", …)` schaltet es für die Wege mit IE/h gleich aus, `globalThis.MIT_PROZENT = 1` lässt es an
- **GLEICHZEITIG:** `GLEICHZEITIG=3 node runden.mjs …` begrenzt, wie viele Browser zugleich laufen. Gilt auch für `alle.mjs`, `daten.mjs`, `mutanten.mjs` und `mutanten-runden.mjs`. `wege`, `neues`, `aussen` und `foto` starten je einen Browser, für einen ruhigen Rechner also einzeln aufrufen
- **mutanten-merk.json:** welcher Beweis einen absichtlichen Fehler zuletzt gefunden hat. Der läuft zuerst, das spart viel Zeit. Darf fehlen
- **Einheit:** Zucker steht seit dem 23.12.2026 überall in mg/dL
- **beweise:** jeder Fehler, der einmal bewiesen war. Er darf nie wiederkommen.
- **beweise-aussehen:** dasselbe für das Aussehen
- **Zufallsklicker:** `node beweise/fuzz.mjs 1 5000` oder mit `tief` am Ende. Andere Startzahl heißt andere Klicks. Mit `uhr` oder `tiefuhr` vergeht zwischen den Klicks auch Zeit, und manchmal reist sie in eine andere Zeitzone. Mit `sprung` dahinter (`uhrsprung`) springt er alle 25 Klicks in einen anderen Bildschirm. Unter `funde` muss `{}` stehen.

Regel: Wird ein Fehler gefunden, kommt zuerst ein Test dazu, der ihn zeigt, dann die Lösung.
