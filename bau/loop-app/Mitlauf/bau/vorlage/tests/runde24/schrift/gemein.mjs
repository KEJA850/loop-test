// Jede Ansicht mit einer breiteren Schrift. Bildschirme und Messen kommen aus runde22/schrift
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde22/schrift/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url)), dort = join(hier, '../../runde22/schrift'), lies = (o, n) => readFileSync(join(o, n), 'utf8') + '\n';
// liste: [Farben, mit Foto, Gerät, Schriftgröße]. BREITER=1.1 nimmt eine andere Breite, ALLE=1 zeigt alle Mängel
export const lauf = (titel, liste) => beweis(titel, lies(dort, 'messen.js') + lies(dort, 'bildschirme.js') + lies(hier, 'breiter.js') + `
// Ein kurzer Titel wie „Fingertest“ darf nicht mitten im Wort umbrechen. Lange Wörter trennt das iPhone richtig, das kann dieser Chrome nicht
const titelbruch=()=>{const h=T.querySelector(".blattkopf h3"),t=h?.firstChild;if(t?.nodeType!==3)return [];return [...t.data.matchAll(/\\S+/g)].filter(m=>m[0].length<=12).filter(m=>{const r=document.createRange();r.setStart(t,m.index);r.setEnd(t,m.index+m[0].length);return new Set([...r.getClientRects()].map(x=>Math.round(x.top))).size>1}).map(m=>"Titel bricht im Wort um: "+m[0])};
const alt={...A},faktor=${+process.env.BREITER || 1.15};
for(const [d,foto,g,f] of ${JSON.stringify(liste)}){A.design=d;A.bild=foto?"data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7":null;anziehen();const ist=breiter(faktor),rot=[];
 for(const [n,auf] of BILDSCHIRME){LAGE.value="normal";W=welt();S=start();auf();stelle(g,f);const m=[...messen(false),...titelbruch()];if(m.length)rot.push(n+": "+m.slice(0,3).join("; "))}
 const name=d+(foto?" mit Foto":"")+", "+g+", Schrift "+f;
 pruefe(name+": Schrift wirklich breiter","mindestens "+faktor+"-mal so breit wie am PC",ist.toFixed(3),ist>faktor-.005);
 pruefe(name+", "+BILDSCHIRME.length+" Bildschirme","kein Mangel",rot.length?rot.length+" mit Mangel\\n              "+rot.slice(0,${process.env.ALLE ? 99 : 14}).join("\\n              "):"kein Mangel",!rot.length)}
document.documentElement.style.setProperty("--dazu",0);Object.assign(A,alt);anziehen();document.documentElement.style.fontSize="";
`);
