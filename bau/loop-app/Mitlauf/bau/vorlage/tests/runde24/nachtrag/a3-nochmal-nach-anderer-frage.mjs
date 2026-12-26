// Fund fuzz 9162: „Nochmal speichern“ verglich mit einer Rückfrage, die sie längst verlassen hat, und speicherte nicht
import { beweis } from './gemein.mjs';
await beweis('Nochmal speichern nach einer anderen Rückfrage', `
const weg=()=>{lage("fehler");k("eintragen");tipp("43");k("feld","dosis");tipp("4");k("art","Nur Essen");k("fragen");const f1=S.frage.titel;k("ja");const f2=S.frage.titel;k("nein");k("art","Korrektur");k("taste","weg");k("art","Nur Essen");k("hypo");k("fragen");return [f1,f2,S.frage?.titel]};
const t=weg(),n=W.eintraege.length;k("ja");pruefe(t.join(" > ")+" > Nochmal speichern","gespeichert, kein „Das hat sich gerade geändert“",(W.eintraege.length-n)+" "+S.meldung+" "+fr(),W.eintraege.length===n+1&&!/geändert/.test(S.meldung+fr()));
// Die Rückfrage davor zählt aber weiter, wenn sie noch gemeint ist
lage("fehler");k("eintragen");tipp("43");k("feld","dosis");tipp("4");k("fragen");k("ja");uhrGeht(1440+30);const m=W.eintraege.length;k("ja");pruefe("Rückfrage, Nicht gespeichert, am nächsten Tag nochmal","die neue Rückfrage, gespeichert ist nichts",(W.eintraege.length-m)+" "+fr().slice(0,80),W.eintraege.length===m&&/gestern/.test(fr()));
JETZT=761;lage("normal");
`);
