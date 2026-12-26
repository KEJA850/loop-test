import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('"Gegen Unterzucker" stellt das Essen auf schnell, beim Ausschalten bleibt schnell stehen', VOR + String.raw`
lage("normal");k("eintragen");k("art","Nur Essen");k("hypo");k("hypo");
pruefe("Schalter an und wieder aus","Essen wirkt normal","Essen wirkt "+S.tempo,S.tempo==="normal");
lage("normal");k("eintragen");k("art","Nur Essen");k("hypo");k("art","Mahlzeit");tipp("60");k("feld","dosis");tipp("5");k("fragen");k("ja");const e=W.eintraege[0];
pruefe("Danach Mahlzeit, 60 g, 5 IE, Wirkdauer nie angetippt","Mahlzeit mit tempo normal",e.typ+" mit tempo "+e.tempo+", mit Loop verglichen: "+(e.loop!=null),e.tempo==="normal");`);
