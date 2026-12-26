import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Rückfrage beim Ändern nennt neue Wirkdauer, Essenszeit und "Gegen Unterzucker" nicht', VOR + String.raw`
lage("normal");k("tab","verlauf");k("oeffne",3);k("aendern");k("essen");k("tempo","langsam");for(let i=0;i<4;i++)k("essvor","5");k("essenok");k("fragen");let f=glatt(S.frage.text);
pruefe("Mahlzeit auf langsam, 20 Min. nach der Dosis geändert","Frage nennt es wie beim Eintragen",f,/langsam/.test(f)&&/20 Min/.test(f));k("ja");
k("oeffne",2);k("aendern");k("hypo");k("fragen");f=glatt(S.frage.text);k("ja");pruefe("Gegen Unterzucker ausgeschaltet (gespeichert: hypo="+eintrag(2).hypo+")","Frage nennt es",f,/Unterzucker/.test(f));`);
