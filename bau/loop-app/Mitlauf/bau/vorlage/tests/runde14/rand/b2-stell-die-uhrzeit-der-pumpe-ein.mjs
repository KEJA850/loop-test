// Neu seit Runde 13. Blatt „Uhr an der Pumpe“: „… und stell die Uhrzeit der Pumpe auf 5 Minuten genau ein.“ Gemeint ist die Wahl in der App, da steht aber: stell die Pumpe um
import { beweis } from './lauf.mjs';
await beweis('Pumpe geht 5 Minuten vor, Blatt „Uhr an der Pumpe“ in der Einrichtung und in den Einstellungen', `
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," "),F=/stell die Uhrzeit der Pumpe[^.]*ein/,G=/hier in der App|An der Pumpe (verstellst|änderst) du/;
document.querySelectorAll("#sprung button")[2].click();k("pumpenuhrblatt");const a=t(".blatt .rumpf");
lage("normal");k("tab","einstellungen");k("pumpenuhrblatt");const b=t(".blatt .rumpf");
for(const [wo,x] of [["Einrichtung, Schritt 3",a],["Einstellungen",b]])pruefe(wo,"klar, dass sie nur in der App etwas wählt und an der Pumpe nichts verstellt",x.slice(0,330),!F.test(x)&&G.test(x));
`);
