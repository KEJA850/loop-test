import { beweis } from './lauf.mjs';
await beweis('Hinweis zur laufenden Pause achtet nicht auf die Uhrzeit der Dosis', `
lage("normal");pause(30);k("eintragen");tipp("45");k("feld","dosis");tipp("4");vor(900);k("fragen");const f=glatt(S.frage.text);k("nein");k("abbrechen");k("ja");
pruefe("Pumpe seit 12:11 pausiert, vergessene Dosis von gestern, 21:41","kein Rat zu „Läuft wieder“: Die Dosis kam vor der Pause, und ohne Vergleich rechnet Loop hier nichts",f,!/Läuft sie schon wieder/.test(f));
lage("normal");k("eintragen");k("art","Korrektur");tipp("2");vor(40);k("fragen");k("ja");k("fertig");const id=W.eintraege[0].id;pause(30);k("oeffne",id);k("aendern");k("zeit","eintrag");for(let i=0;i<4;i++)k("vor","-5");k("zeitok");k("fragen");const g=glatt(S.frage.text);
pruefe("Pumpe seit 12:11 pausiert, Pumpendosis von 12:01 auf 12:21 geändert","derselbe Hinweis auf die notierte Pause wie beim Eintragen",g,/pausiert/.test(g));`);
