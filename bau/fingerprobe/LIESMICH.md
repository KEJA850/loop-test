# Fingerprobe

Eine kleine iOS-App aus neutralen Flächen, dazu Tests mit echten Berührungen im Simulator. Sie klärt, wann ein Finger auf einer selbst gebauten Schaltfläche zählt, wenn iOS dazwischenfunkt.

**Die Fragen**
1. Ein Finger liegt auf einer Fläche, und das Blatt darunter geht zu, oder etwas legt sich darüber. Was meldet iOS dem Finger dann?
2. Nimmt ein rollendes Feld einer Fläche den Finger weg, der nur ein paar Punkte wandert?
3. Nimmt eine verdeckte Fläche wirklich nichts an?
4. Kommt bei schnellem Tippen mit zwei überlappenden Fingern jedes Zeichen an?
5. Weiß die App nach einem Hänger noch, wann der Finger wirklich aufsetzte?

**Zwei Arten von Flächen**
- **streng:** zählt nur, wer auf der sichtbaren Fläche aufsetzt, darauf bleibt und dort loslässt. Einen Finger, den iOS wegnimmt, zählt sie nie.
- **nachsichtig:** zählt im Zweifel, und zwar genau einmal. Auch ein Finger, den iOS wegnimmt, gilt, wenn er noch auf der Fläche lag und höchstens 10 Punkte gewandert ist.

## Aufbau

| Datei | Was darin steht |
|---|---|
| `App/Fingerregel.swift` | die ganze Entscheidung, ohne UIKit. Dazu die eine Stelle, die Fingerzeiten umrechnet, und die Reihenfolge überlappender Finger |
| `App/Fingerknopf.swift` | die Fläche als eigene `UIView`, und ein rollendes Feld, das ihr den Finger lässt |
| `App/Meldebuch.swift` | schreibt jede Meldung von iOS auf, am Fenster und an der Fläche |
| `App/Buehne.swift`, `App/Stand.swift` | die Lagen, und was die App dem Test sagt |
| `UITests/Fingertests.swift` | die Tests. `UITests/Handspiel.m` spielt mehrere Finger mit inneren Namen von XCTest |
| `Tests/KnopfTests`, `attrappen` | dieselbe Fläche unter Linux, mit nachgemachtem UIKit |

**Der Maßstab ist immer, was iOS dem Fenster meldete,** nicht, was der Test vorhatte. XCTest setzt einen zweiten Finger, der später dazukommt, manchmal doppelt auf, und lässt Pausen zwischen Fingern in einem Auftrag weg.

**Rot wird ein Test nur aus zwei Gründen:** Eine Fläche zählt falsch, oder der Finger kam gar nicht so an, dass etwas gezeigt wäre. Übersprungen wird nichts. Was iOS von sich aus macht, wird nur aufgeschrieben.

## Prüfen

- Auf GitHub: „8. Fingerprobe“ von Hand starten. Die Zusammenfassung zeigt je Lage, wie oft gezählt wurde und was iOS meldete. Alle Meldungen stehen im Protokoll hinter `FP-ZEILE`.
- Unter Linux mit Swift 6: `pruefung/pruefen.sh`.
- Nach einer neuen oder umbenannten Datei: `python3 projekt_machen.py`.
