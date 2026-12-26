import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Nach "Zurück" aus dem Lieblingsessen gehen getippte Ziffern ins Leere', VOR + String.raw`
lage("normal");k("eintragen");tipp("45");k("feld","dosis");k("essen");k("favneu");k("zuessen");k("essenok");
pruefe("Gewähltes Feld wieder im Eintragen","Deine Dosis",gew()+" (S.feld="+S.feld+")",gew()!=="kein Feld");
tipp("4");pruefe("Dosis 4 getippt","4 IE",(S.dosis||"leer")+", Ziffer liegt im Feld "+S.feld+", "+(T.querySelector(".fehlt")?.innerText||""),S.dosis==="4");
lage("normal");k("eintragen");k("essen");k("favliste");k("favoeffne",1);k("zuessen");k("essenzurueck");tipp("45");
pruefe("Ändern oder löschen, Zurück, Abbrechen, dann 45 g getippt","45",S.kh||"leer",S.kh==="45");`);
