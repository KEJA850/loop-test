// Was über die Brücke auffiel: Unsichtbare Merker in der Rückfrage zählen nicht als Änderung, und „Nichts geändert“ kann nicht scheitern
import { beweis } from './gemein.mjs';
await beweis('Rückfrage und nichts geändert', `
JETZT=761;LAGE.value="normal";W=welt();S=start();zeichne();
dosis("50","4");k("verz");tipp("2");k("feld","std");tipp("2");k("zeit","eintrag");k("vor","30");k("zeitok");k("fragen");k("ja");fertig();
k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("fragen");const f=S.frage.text,m=/<!--\\d+ /.test(f);
// Nach einem Neustart zählt die Seite neu: derselbe Eintrag, eine andere Zahl
const e=W.eintraege.find(e=>e.verz&&e.id>10);e.id+=40;const davor=S.frage;frageNeu(S);pruefe("dieselben Worte, nur die innere Nummer ist anders","keine neue Rückfrage, kein „Das hat sich gerade geändert“",m+" "+(S.frage===davor)+" "+!!S.frage.neu,m&&S.frage===davor&&!S.frage.neu);
e.du=3;frageNeu(S);pruefe("jetzt steht wirklich etwas anderes da","neue Rückfrage mit dem Satz",String(!!S.frage.neu),!!S.frage.neu);
lage("fehler");k("oeffne",1);k("aendern");k("fragen");k("ja");pruefe("Ändern ohne Änderung, Speichern ginge gerade nicht","Nichts geändert.",S.meldung+" "+fr(),S.meldung==="Nichts geändert."&&!S.frage);
k("oeffne",1);k("aendern");k("feld","dosis");tipp("5");k("fragen");k("ja");pruefe("mit Änderung","Nicht gespeichert",fr(),/^Nicht gespeichert/.test(fr()));
lage("normal");
`);
