import { beweis } from './lauf.mjs';
await beweis('Dosis von gestern Abend: „Gespeichert“ und „Um 21:41 sind schon …“ nennen den Tag nicht', `
lage("normal");mahl("45","4",900);const a=T.querySelector(".gesichert").innerText.trim();k("fertig");
pruefe("Um 12:41 eine Dosis von gestern, 21:41 eingetragen","Gespeichert: 4,0 IE, gestern, 21:41",a,/gestern/i.test(a));
k("eintragen");k("art","Korrektur");tipp("2");vor(890);k("fragen");const f=glatt(S.frage.text);k("ja");k("fertig");pruefe("Zweite Dosis von gestern, 21:51","Uhrzeit der schon eingetragenen Dosis mit „gestern“",f.split(" / ")[0],/gestern/i.test(f.split(" / ")[0]));
k("eintragen");k("art","Korrektur");tipp("1");vor(895);k("fragen");const g=glatt(S.frage.text);pruefe("Dritte Dosis von gestern, 21:46","beide Uhrzeiten mit „gestern“",g.split(" / ")[0],/gestern/i.test(g.split(" / ")[0]));`);
