import { beweis } from './gemein.mjs';
await beweis('Abgebrochenen Bolus nach vorn verschoben, eine Pause fällt hinein: Die Rückfrage sagt nichts', `
leer();pausiert(um(9,30));wieder(um(9,50));mahl("60","6",um(11,0),{verz:["3","3"]});fertig();const id=neuest().id;oeffne(id);k("abbruch");k("zeit","abbruch");uhrStellen(um(12,0));k("zeitok");tipp("4");k("abbruchok");
oeffne(id);k("aendern");zeitSetzen(um(9,15));k("fragen");const f=fr();k("ja");oeffne(id);
pruefe("Pause 09:30 bis 09:50, Bolus von 11:00 auf 09:15 berichtigt, Abbruch 12:00","Die Rückfrage nennt die Pause von 09:30 (T14)","Frage: "+f+" | Eintrag danach: "+bl(),/09:30/.test(f)||!/Noch offen/.test(bl()));`);
