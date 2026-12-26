import { beweis } from '../../beweise/lauf.mjs';
const VOR = String.raw`const kb=(t,x)=>{sperrBis=0;const b=[...T.querySelectorAll('.blatt [data-tu="'+t+'"],.teilen [data-tu="'+t+'"],.frage [data-tu="'+t+'"]')].find(e=>x===undefined||e.dataset.w===x);if(!b||b.disabled)throw Error("Knopf fehlt: "+t);b.click()},glatt=s=>String(s).replace(/<br>/g," ").replace(/<[^>]*>/g,"").replace(/\s+/g," "),gew=()=>[...T.querySelectorAll(".blatt .feld[aria-pressed=true]")].map(e=>e.innerText.replace(/\s+/g," ")).join(" + ")||"kein Feld";`;
await beweis('Pumpe pausiert getippt, dann Nur Essen gespeichert: Pause ist still weg', VOR + String.raw`
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("art","Nur Essen");tipp("15");k("hypo");k("fragen");
const f=glatt(S.frage?.text||""),m=S.meldung;if(S.frage)k("ja");
pruefe("Hinweis, dass die Pumpenänderung noch fehlt (wie bei Mahlzeit und Korrektur)","Deine Pumpenänderung ist noch nicht notiert","Frage: "+(f||"keine")+", Meldung: "+m,!!laufend()||/noch nicht notiert/.test(f+m));
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("art","Korrektur");tipp("1");k("fragen");
pruefe("Gegenprobe Korrektur","Hinweis steht da",glatt(S.frage.text),/noch nicht notiert/.test(S.frage.text));`);
