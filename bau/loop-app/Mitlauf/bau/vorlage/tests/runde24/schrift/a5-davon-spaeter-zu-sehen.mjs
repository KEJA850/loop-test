// Sie schaltet „Teil verzögert abgegeben“ ein: Das gewählte Feld „Davon später“ muss ganz zu sehen sein, nicht halb unter dem Kopf. Gefunden von der Hülle am kleinsten iPhone (320 x 568)
// Bei normaler Schrift steht auch „Verteilt über“ gleich mit im Bild. Bei größerer zählt das gewählte Feld
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde22/schrift/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url)), dort = join(hier, '../../runde22/schrift'), lies = (o, n) => readFileSync(join(o, n), 'utf8') + '\n';
await beweis('Davon später ganz zu sehen', lies(dort, 'messen.js') + lies(hier, 'breiter.js') + `
const alt={...A};GERAET.se=[375,667,20,0];let BEIDE=0;
const beide=()=>{const R=e=>e.getBoundingClientRect(),bl=T.querySelector(".blatt"),o=Math.max(...[...bl.querySelectorAll(":scope > .blattkopf,:scope > .test,:scope > .meldezeile")].map(e=>R(e).bottom)),u=R(bl.querySelector(".tasten")).top,a=R(q("feld","spaeter")),b=R(q("feld","std"));BEIDE++;return a.top>=o-1&&b.bottom<=u+1?[]:["nicht beide Felder zu sehen"]};
for(const d of ["klar","kontrast"]){A.design=d;anziehen();for(const g of ["klein","se","normal"])for(const x of [1,1.15]){const rot=[];breiter(x);
 for(const f of [17,19,23,28,33,40,47,53])for(const art of ["Mahlzeit","Korrektur"]){LAGE.value="normal";W=welt();S=start();stelle(g,f);k("eintragen");if(art==="Korrektur")k("art",art);else tipp("45");k("feld","dosis");tipp("6");k("verz");
  const schau=wo=>{const m=[...messen(false).filter(z=>/gewähltes Feld/.test(z)),...(f<=17?beide():[])];if(S.feld!==wo)m.push("gewählt ist "+S.feld);if(m.length)rot.push("Schrift "+f+", "+art+", "+wo+": "+m.join("; "))};schau("spaeter");tipp("3");schau("spaeter");k("feld","std");schau("std");k("feld","spaeter");schau("spaeter")}
 pruefe(d+", "+g+(x>1?", 15 % breiter":"")+", alle Schriftgrößen","immer ganz zu sehen",rot.length?rot.length+" nicht: "+rot.slice(0,6).join(" | "):"immer ganz zu sehen",!rot.length)}}
pruefe("beide Felder zusammen im Bild","bei jeder Farbe und jedem Gerät geprüft",BEIDE+" Mal",BEIDE===2*3*2*2*4);
document.documentElement.style.setProperty("--dazu",0);Object.assign(A,alt);anziehen();document.documentElement.style.fontSize="";
`);
