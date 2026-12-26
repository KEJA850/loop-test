import { beweis } from './lauf.mjs';
await beweis('Pause nachgetragen, die vor dem eingetragenen Abbruch liegt: Schon die Rückfrage nennt „Abbruch berichtigen“', `
lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("4,5");k("abbruchok");
k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);k("fragen");const f=glatt(S.frage.text);
pruefe("Rückfrage zur Pause ab 12:11, Abbruch steht um 12:41","nennt 12:41 und „Abbruch berichtigen“",f,/12:41/.test(f)&&/Abbruch berichtigen/.test(f));
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);k("fragen");const g=glatt(S.frage.text);pruefe("Gegenprobe ohne verzögerten Bolus","kein Hinweis",g,!/Abbruch/.test(g));`);
