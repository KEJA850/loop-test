// Gleich nach dem Speichern steht der ganze Vergleich ohne Rollen im Bild, auch wenn noch etwas offen ist und die Schrift 15 % breiter ist
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde13/tag/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url));
await beweis('Vergleich ohne Rollen', readFileSync(join(hier, 'breiter.js'), 'utf8') + `
const alt={...A},faelle={"offener Abbruch":()=>{mahl("60","6",um(9,39),{verz:["3","4"]});fertig();pausiert(um(10,30));wieder(um(10,50));mahl("45","4",null)},"laufende Pause":()=>{pausiert(um(11,30));mahl("","2",um(12,35),{kor:1})},"beendete Pause":()=>{pausiert(um(11,30));wieder(null);mahl("45","4",um(12,30))},"nichts offen":()=>mahl("45","4",null)};
for(const d of ["klar","zitrone","tagebuch","kontrast"]){A.design=d;anziehen();breiter(1.15);for(const n in faelle){leer();faelle[n]();const r=T.querySelector(".rumpf"),t=bl();
 pruefe(d+", "+n,(n==="nichts offen"?"ohne":"mit")+" „Noch offen“, passt ins Bild",r.scrollHeight+" von "+r.clientHeight+" | "+t.slice(0,60),/Noch offen/.test(t)===(n!=="nichts offen")&&/Loop hätte/.test(t)&&r.scrollHeight<=r.clientHeight+1)}}
document.documentElement.style.setProperty("--dazu",0);Object.assign(A,alt);anziehen();
`);
