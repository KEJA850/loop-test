import { beweis } from './lauf.mjs';
await beweis('Bolus mit eingetragenem Abbruch ändern: Getippte Ziffern landen in der unsichtbaren Dosis', `
lage("normal");verz("50","6","3","2",60);k("fertig");let id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("3,9");k("abbruchok");
k("oeffne",id);k("aendern");const da=[...T.querySelectorAll(".blatt .feld")].map(f=>f.innerText.replace(/\\s+/g," ")),an=T.querySelectorAll(".blatt .feld[aria-pressed=true]").length;
pruefe("Mahlzeit: Tasten sind da, Felder: "+da.join(" | "),"genau ein sichtbares Feld ist gewählt",an+" gewählt",an===1);
tipp("20");k("fragen");const f=S.frage.text.replace(/<[^>]*>/g," ");k("ja");pruefe("sie tippt 20 für 20 g","20 g, Dosis bleibt 3,9 IE",E(id).gramm+" g, "+E(id).dosis+" IE ("+f+")",E(id).gramm===20&&E(id).dosis===3.9);
lage("normal");k("eintragen");k("art","Korrektur");tipp("4");k("verz");tipp("2");k("feld","std");tipp("2");vor(60);k("fragen");k("ja");k("fertig");id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("2,5");k("abbruchok");k("oeffne",id);k("aendern");
const tasten=!!T.querySelector(".blatt .tasten"),felder=T.querySelectorAll(".blatt .feld").length;pruefe("Korrektur: kein Zahlenfeld zu sehen","keine Zifferntasten",(tasten?"Tasten da":"keine Tasten")+", "+felder+" Felder",!(tasten&&!felder));`);
