// Der Wert steht genau dann neben seinem Text, wenn das längste Wort und er zusammen in die Zeile passen. Sonst steht er darunter. Der Haken beim Insulin ebenso
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde22/schrift/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url)), dort = join(hier, '../../runde22/schrift'), lies = (o, n) => readFileSync(join(o, n), 'utf8') + '\n';
await beweis('Wert neben dem Text', lies(dort, 'messen.js') + lies(dort, 'bildschirme.js') + lies(hier, 'breiter.js') + `
const alt={...A};let D=0,U=0;
for(const [d,g,f,x] of [["klar","klein",17,1],["klar","klein",23,1],["klar","normal",17,1.15],["klar","normal",23,1],["tagebuch","klein",17,1],["tagebuch","normal",23,1.15]])for(const n of ["Deine Werte","Insulin"]){A.design=d;A.bild=null;anziehen();breiter(x);LAGE.value="normal";W=welt();S=start();BILDSCHIRME.find(b=>b[0]===n)[1]();stelle(g,f);
 const z=[...T.querySelectorAll(".blatt .liste > .reihe-knopf")].filter(e=>e.children.length>1&&e.getClientRects().length),falsch=z.filter(e=>{const s=e.firstElementChild,w=e.lastElementChild,st=getComputedStyle(e),platz=e.clientWidth-parseFloat(st.paddingLeft)-parseFloat(st.paddingRight),unten=w.getBoundingClientRect().top>=s.getBoundingClientRect().bottom-1;
  const k=s.cloneNode(true);k.style.cssText="position:absolute;flex:none;width:min-content";e.append(k);const wort=k.getBoundingClientRect().width;k.remove();const breite=wort+parseFloat(st.columnGap)+w.getBoundingClientRect().width;unten?U++:D++;return Math.abs(breite-platz)>=1&&(breite<=platz)===unten}).map(e=>e.innerText.replace(/\\s+/g," ").slice(0,30));
 pruefe(d+", "+g+", Schrift "+f+(x>1?", 15 % breiter":"")+", "+n+", "+z.length+" Zeilen mit Wert","jeder dort, wo er hingehört",falsch.join("; ")||"stimmt",z.length>0&&!falsch.length)}
pruefe("beides kam vor","daneben und darunter",D+" daneben, "+U+" darunter",D>15&&U>3);
document.documentElement.style.setProperty("--dazu",0);Object.assign(A,alt);anziehen();document.documentElement.style.fontSize="";
`);
