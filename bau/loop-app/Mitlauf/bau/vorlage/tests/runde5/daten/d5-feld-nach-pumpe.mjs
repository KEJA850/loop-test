import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Nur Essen, zwischendurch Pumpe notiert: Ziffern landen in der unsichtbaren Dosis', VOR + String.raw`
lage("normal");k("eintragen");k("art","Nur Essen");tipp("15");k("art","Pumpe");k("pumpe","Pausiert");k("fragen");k("ja");
pruefe("Zurück bei Nur Essen, gewähltes Feld","Kohlenhydrate",gew()+" (S.feld="+S.feld+")",/Kohlenhydrate/.test(gew()));
tipp("20");pruefe("20 g getippt","20 g, keine Dosis",S.kh+" g, Dosis "+(S.dosis||"leer"),S.kh==="20"&&!S.dosis);
k("fragen");pruefe("Rückfrage danach","keine Rede von Insulin",glatt(S.frage?.text||"keine Frage"),!/IE getippt/.test(S.frage?.text||""));`);
