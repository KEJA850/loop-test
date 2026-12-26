// Jeder Bildschirm in jeder Schriftgröße des iPhones, am kleinen und am normalen Gerät, mit offenen Ziffern: nichts abgeschnitten, nichts unerreichbar, das gewählte Feld immer zu sehen
// Aufgeteilt auf a1, a4, a5 und a6. Andere Stufen: STUFEN=19,33 davor, alle Mängel: ALLE=1
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from './gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url));
export const lauf = (geraet, stufen) => beweis(`Große Schrift, ${geraet}es iPhone`, readFileSync(join(hier, 'messen.js'), 'utf8') + readFileSync(join(hier, 'bildschirme.js'), 'utf8') + `
for(const g of ${JSON.stringify([geraet])})for(const f of ${JSON.stringify(process.env.STUFEN ? process.env.STUFEN.split(',').map(Number) : stufen)}){const rot=[];for(const [n,auf] of BILDSCHIRME){LAGE.value="normal";W=welt();W.pumpenuhr.gleich=true;S=start();auf();if(f<=23){stelle(g,17);NORMAL=groessen()}stelle(g,f);const m=messen(f<=23);if(m.length)rot.push(n+": "+m.slice(0,3).join("; "))}
 pruefe(g+", Schrift "+f+", "+BILDSCHIRME.length+" Bildschirme","kein Mangel",rot.length?rot.length+" mit Mangel\\n              "+rot.slice(0,${process.env.ALLE ? 99 : 14}).join("\\n              "):"kein Mangel",!rot.length)}
document.documentElement.style.fontSize="";
`);
