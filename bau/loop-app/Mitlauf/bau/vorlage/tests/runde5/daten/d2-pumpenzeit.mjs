import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Beginn der Pumpenänderung springt nach einem Umweg still auf Jetzt', VOR + String.raw`
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","30");k("zeitok");
const vorher=glatt(q("zeit","eintrag").innerText);k("art","Mahlzeit");k("art","Pumpe");
pruefe("Pausiert bleibt gewählt, Beginn bleibt",vorher,S.pumpe+", "+glatt(q("zeit","eintrag").innerText),/12:11/.test(q("zeit","eintrag").innerText));
k("fragen");k("ja");pruefe("Gespeicherter Beginn der Pause","12:11",uhr(abs(W.eintraege[0])),W.eintraege[0].zeit===731);`);
