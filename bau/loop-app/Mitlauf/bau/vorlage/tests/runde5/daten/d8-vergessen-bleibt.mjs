import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Hinweis "es ist nichts eingetragen" bleibt nach dem Eintragen stehen', VOR + String.raw`
lage("vergessen");T.querySelector('.wichtig [data-tu=eintragen]').click();tipp("45");k("feld","dosis");tipp("4");k("fragen");k("ja");k("fertig");
const h=glatt(T.querySelector(".wichtig")?.innerText||"kein Hinweis");
pruefe("45 g und 4 IE um 12:41 gespeichert, Seite Heute","kein Hinweis mehr",h+" Darunter: "+glatt(T.querySelector(".liste button").innerText),!/nichts eingetragen/.test(h));`);
