import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Fingertest und Lieblingsessen verwerfen Getipptes ohne Rückfrage', VOR + String.raw`
const eing=(n,v)=>{const e=T.querySelector('[data-eingabe="'+n+'"]');e.value=v;e.dispatchEvent(new Event("input",{bubbles:true}))};
lage("alt");k("fingertest");tipp("115");k("abbrechen");pruefe("Fingertest 115 getippt, Abbrechen","Eingabe verwerfen?",S.frage?.titel||"keine Frage, Wert weg",!!S.frage);
lage("normal");k("eintragen");k("essen");k("favneu");eing("favname","Lasagne");tipp("70");k("zuessen");pruefe("Lasagne, 70 g getippt, Zurück","Eingabe verwerfen?",S.frage?.titel||"keine Frage, Lieblingsessen: "+W.fav.map(f=>f.n).join(", "),!!S.frage);
lage("normal");dosis("45","");k("abbrechen");pruefe("Gegenprobe Eintragen","Eingabe verwerfen?",S.frage?.titel||"keine Frage",!!S.frage);`);
