// „Einstellungen“ ist das längste Wort in Überschrift und Reiter. Es bricht nie mitten im Wort um und ragt nie hinaus, und im Reiter bleibt ringsum etwas Luft in der dunklen Markierung (Bild der Hülle vom kleinsten iPhone, Schrift 53)
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde22/schrift/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url)), dort = join(hier, '../../runde22/schrift'), lies = (o, n) => readFileSync(join(o, n), 'utf8') + '\n';
await beweis('Einstellungen als ganzes Wort', lies(dort, 'messen.js') + lies(hier, 'breiter.js') + `
const alt={...A};GERAET.se=[375,667,20,0];let N;
for(const [d,foto] of [["klar",0],["klar",1],["zitrone",0],["tagebuch",0],["tagebuch",1],["kontrast",0],["kontrast",1]])for(const g of ["klein","se","normal"]){A.design=d;A.bild=foto?"data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7":null;anziehen();breiter(1.15);const titel=[],reiter=[];
 for(const f of [17,19,23,28,33,40,47,53]){LAGE.value="normal";W=welt();S=start();stelle(g,f);k("tab","einstellungen");
  const zeilen=(e,t)=>{const r=document.createRange();r.selectNodeContents(t);return new Set([...r.getClientRects()].map(x=>Math.round(x.top))).size},text=(e,w)=>{const l=document.createTreeWalker(e,4);let n;while(n=l.nextNode())if(n.data.trim()===w)return n};
  const h=T.querySelector(".titel h3"),z=zeilen(h,text(h,"Einstellungen"));const R=T.getBoundingClientRect(),box=e=>e.getBoundingClientRect(),tr=document.createRange();tr.selectNodeContents(h);const drueber=Math.max(box(h).right,tr.getBoundingClientRect().right)-(R.right-20),leiste=Math.max(box(T.querySelector(".tabs")).right,...[...T.querySelectorAll(".tabs button")].map(e=>box(e).right))-(R.right-20);
  if(z!==1)titel.push("Schrift "+f+": "+z+" Zeilen");if(drueber>1)titel.push("Schrift "+f+": "+drueber.toFixed(0)+" px zu breit");if(leiste>1)reiter.push("Schrift "+f+": Leiste "+leiste.toFixed(0)+" px zu breit");
  const gr=e=>parseFloat(getComputedStyle(e).fontSize);if(f===17)N=[gr(h),gr(q("tab","heute"))];if(f>=23&&gr(h)<N[0]*1.09)titel.push("Schrift "+f+": wächst kaum mit, "+N[0]+" auf "+gr(h).toFixed(1));if(f>=23&&gr(q("tab","heute"))<N[1]*1.09)reiter.push("Schrift "+f+": wächst kaum mit, "+N[1]+" auf "+gr(q("tab","heute")).toFixed(1));
  const b=q("tab","einstellungen"),r=document.createRange();r.selectNodeContents(text(b,"Einstellungen"));const x=r.getBoundingClientRect(),y=b.getBoundingClientRect(),luft=Math.min(x.left-y.left,y.right-x.right);if(luft<3)reiter.push("Schrift "+f+": "+luft.toFixed(1)+" px")}
 const name=d+(foto?" mit Foto":"")+", "+g+", 15 % breiter";
 pruefe(name+": Überschrift","eine Zeile, im Bild, wächst mit","".concat(titel.join("; "))||"gut",!titel.length);
 pruefe(name+": Reiter","mindestens 3 px Luft links und rechts",reiter.join("; ")||"genug Luft",!reiter.length)}
document.documentElement.style.setProperty("--dazu",0);Object.assign(A,alt);anziehen();document.documentElement.style.fontSize="";
`);
