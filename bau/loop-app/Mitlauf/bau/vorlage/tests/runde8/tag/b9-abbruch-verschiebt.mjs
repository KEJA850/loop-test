import { beweis } from './lauf.mjs';
await beweis('Beginn eines abgebrochenen verzögerten Bolus berichtigt: Die eingetragene Abbruchzeit rutscht still mit', `
lage("normal");verz("40","4","3","4",120);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");k("zeit","abbruch");while(S.vor<60)k("vor","+60");k("zeitok");const steht=blattText().match(/Abgebrochen um ([\\d:]+)/)[1];tipp("2");k("abbruchok");
const vorher=E(id).verzoegert.abgebrochen.slice(11,16);k("oeffne",id);k("aendern");vor(150);k("fragen");const f=glatt(S.frage.text);k("ja");const nach=E(id);
pruefe("Bolus 10:41, von ihr eingetragen: Abgebrochen um "+steht+" (Datei "+vorher+"). Danach nur den Beginn auf 10:11 berichtigt. Rückfrage: "+f,"Abbruch bleibt 11:41, oder die Rückfrage nennt die neue Zeit","Datei: Beginn "+nach.zeit.slice(11,16)+", abgebrochen "+nach.verzoegert.abgebrochen.slice(11,16),nach.verzoegert.abgebrochen.slice(11,16)===steht||/abgebrochen/i.test(f));`);
