// T24: „Schau in die Dexcom-App“ gehört zu „– –“, TIEF und HOCH auf dem Sperrbildschirm UND in der großen Anzeige neben der Kamera. Bei Bluetooth aus und beim Aufwärmen gehört er weg
import { beweis } from './lauf.mjs';
await beweis('Große Anzeige neben der Kamera (gedrückt halten) gegen Sperrbildschirm', `
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," "),R=/Schau in die Dexcom-App/;
for(const l of ["alt","gesperrt","tief","hoch","bluetooth","waermt","normal"]){lage(l);k("raus");k("insel");const e=T.querySelector(".insel.gross"),g=t(".insel.gross"),a=e.getAttribute("aria-label"),passt=e.scrollHeight<=e.clientHeight+1&&e.scrollWidth<=e.clientWidth+1&&e.getBoundingClientRect().bottom<T.getBoundingClientRect().bottom;k("insel");k("sperren");const s=t(".sperrkarte");k("rein");
pruefe("Lage "+l,"Satz gleich wie auf dem Sperrbildschirm ("+(R.test(s)?"ja":"nein")+"), auch vorgelesen, passt ins Bild",g+" | vorgelesen: "+a+" | passt: "+passt,R.test(g)===R.test(s)&&R.test(a)===R.test(s)&&passt)}
`);
