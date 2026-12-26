import { beweis } from './lauf.mjs';
await beweis('tag-2: „Vorzeitig abgebrochen“ schlägt das geplante Ende vor', `
lage("normal");W.eintraege=[];zeichne();mahl(45,"6",240,{verz:["4","3"]});fertig();const id=W.eintraege[0].id;
k("tab","verlauf");k("oeffne",id);k("abbruch");const zeit0=q("zeit","abbruch").innerText.replace(/\\s+/g," ");tipp("3,3");
const b=blattText(),zu=q("abbruchok").disabled;
pruefe("6 IE ab 08:41 über 3 h, nur 3,3 IE angekommen: Zeit nicht gewählt","Speichern gesperrt oder ein Hinweis, denn um 11:41 wäre alles abgegeben gewesen",zeit0+" | Speichern "+(zu?"gesperrt":"geht")+" | "+b.slice(b.indexOf("Geplant"),b.indexOf("Speichern")),zu);
if(!zu){k("abbruchok");pruefe("In der Datei","Abbruch vor dem geplanten Ende",JSON.stringify(datenDatei().eintraege[0].verzoegert),false)}
else{k("zeit","abbruch");zeit(180);k("zeitok");pruefe("Mit der richtigen Zeit 09:41 geht es","Speichern geht",q("abbruchok").disabled?"gesperrt":"geht",!q("abbruchok").disabled);
 k("abbruchok");k("oeffne",id);k("abbruch");k("zeit","abbruch");zeit(60);k("zeitok");k("feld","menge");tipp("6");pruefe("Doch ganz abgegeben: 6 IE um 11:41 geht weiter","Speichern geht",q("abbruchok").disabled?"gesperrt":"geht",!q("abbruchok").disabled)}
`);
