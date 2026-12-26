// tag-4 mit Pause statt zweitem Bolus; und die naechste Dosis danach. Dazu tag-1: Wie weit kommt man mit „Zurück“?
import { beweis } from './lauf.mjs';
await beweis('Pause nachgetragen, Abbruch steht zu spät', `
lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("4,5");k("abbruchok");const f=glatt(pause(30));const h=txt();
pruefe("Pause 12:11 nachgetragen: "+f.slice(-190),"Heute sagt Abbruch berichtigen",(h.match(/Letzte Einträge.{0,260}/)||[""])[0],/Abbruch berichtigen/.test(h));
wieder(0);k("eintragen");k("art","Korrektur");tipp("1");k("fragen");pruefe("naechste Dosis","Frage nennt den falschen Abbruch",glatt(S.frage.text),/bbruch/.test(S.frage.text));`);
