import { beweis } from './lauf.mjs';
await beweis('„Abbruch berichtigen“, nur die Zeit war falsch', `
lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("3,75");k("abbruchok");k("oeffne",id);k("abbruch");
const b=blattText();pruefe("Blatt nach dem Öffnen","die eingetragenen 3,75 IE sind zu sehen",b,/3,75/.test(b));
k("zeit","abbruch");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");k("blattzurueck");pruefe("Zeit auf 12:11 gestellt, dann „Zurück“","fragt „Eingabe verwerfen?“ wie bei „Gilt seit“",S.frage?S.frage.titel:"keine Frage, Abbruch steht weiter auf "+E(id).verzoegert.abgebrochen.slice(11,16),!!S.frage);`);
