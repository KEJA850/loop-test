// „Ja, mit Pen oder Spritze“, „Nicht gespeichert“, „Zurück“, nochmal „Dosis eintragen“: Die zweite Rückfrage spielt beide Antworten als Pen durch
import { beweis } from './gemein.mjs';
await beweis('Rückfrage nach „Nicht gespeichert“', `
leer();pausiert(um(10,41));wieder(um(11,41));mahl("30","2",um(12,41));fertig();W.lage="fehler";S=start();zeichne();k("eintragen");tipp("45");k("feld","dosis");tipp("4");zeitSetzen(um(11,1));k("fragen");const eins=fr();k("ja","pen");const nicht=fr();k("nein");k("fragen");const zwei=fr();
pruefe("Pause 10:41 bis 11:41, 2 IE um 12:41 mit Vergleich, jetzt 4 IE um 11:01. Pen, "+nicht.split(" | ")[0]+", Zurück, nochmal","Dieselbe Rückfrage wie beim ersten Mal, mit „Nur bei ‚Ja, mit der Pumpe‘: Auch der Eintrag von 12:41 …“",zwei.slice(-260),eins===zwei);
// Ein echter Fehler beim Speichern geht vorbei. Klappt es beim zweiten Mal gleich, steht in der Datei „pen“, obwohl sie „Ja, mit der Pumpe“ getippt hat
W.lage="normal";k("ja");const e=datenDatei().eintraege.find(e=>e.dosis===4);pruefe("Speichern geht inzwischen wieder, sie tippt „Ja, mit der Pumpe“","womit: pumpe","womit: "+e?.womit,e?.womit==="pumpe");
`);
