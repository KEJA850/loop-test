// Dasselbe in den anderen Farben und mit eigenem Foto: Dort sind Ränder, Schriften und Zahlen anders breit
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from './gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url));
await beweis('Große Schrift in anderen Farben', readFileSync(join(hier, 'messen.js'), 'utf8') + readFileSync(join(hier, 'bildschirme.js'), 'utf8') + `
const alt={...A},BILD=Object.values(typeof BEISPIELE==="object"?BEISPIELE:{})[0];
for(const [d,foto] of [["zitrone",0],["tagebuch",0],["kontrast",0],["klar",1],["kontrast",1]]){A.design=d;A.bild=foto?"data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7":null;anziehen();
 for(const [g,f] of [["klein",17],["klein",23],["klein",53],["normal",23]]){const rot=[];for(const [n,auf] of BILDSCHIRME){LAGE.value="normal";W=welt();S=start();auf();stelle(g,f);const m=messen(false);if(m.length)rot.push(n+": "+m.slice(0,3).join("; "))}
 pruefe(d+(foto?" mit Foto":"")+", "+g+", Schrift "+f,"kein Mangel",rot.length?rot.length+" mit Mangel\\n              "+rot.slice(0,8).join("\\n              "):"kein Mangel",!rot.length)}}
Object.assign(A,alt);anziehen();document.documentElement.style.fontSize="";
`);
