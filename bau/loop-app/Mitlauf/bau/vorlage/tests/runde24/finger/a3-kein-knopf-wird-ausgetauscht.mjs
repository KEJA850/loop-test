// Zufall: Im selben Blatt bleibt jeder Knopf derselbe, den es vorher und nachher gibt. Und das Bild ist trotzdem genau so wie neu gemalt. SAAT=7 KLICKS=3000 node a3-…
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { beweis } from '../../runde22/schrift/gemein.mjs';
const hier = dirname(fileURLToPath(import.meta.url));
await beweis('Kein Knopf wird ausgetauscht', readFileSync(join(hier, '../../beweise/wie-neu.js'), 'utf8') + `
let z=${+process.env.SAAT || 1};const r=()=>(z=z*48271%2147483647)/2147483647,KLICKS=${+process.env.KLICKS || 2500};
const name=b=>b.dataset.tu+" "+b.dataset.w,merke=()=>{const l=new Map();for(const b of T.querySelectorAll(".blatt [data-tu]")){const n=name(b);b.WO=b.parentElement.className;l.has(n)?l.get(n).push(b):l.set(n,[b])}return l};
const getauscht={},anders=[],zahl={blatt:0,geblieben:0,taste:0,umgebaut:0};      // umgebaut: Der Knopf steckt jetzt in einer anderen Zeile, zum Beispiel „Kohlenhydrate“ mit dem Stern daneben
// Dazwischen kommt an, was sonst von selbst kommt
const vonSelbst=[()=>{uhrGeht(JETZT+1)},()=>{sagen("Gespeichert.")},()=>{S.meldung=""},()=>{W.zucker={zustand:"wert",wert:60+Math.floor(r()*200),pfeil:"→",wort:"stabil",zeit:JETZT}}];
LAGE.value="normal";W=welt();S=start();zeichne();
for(let i=0;i<KLICKS;i++){if(i%250===0){LAGE.value=["normal","pause","keinsensor","reise","normal"][Math.floor(r()*5)];W=welt();S=start({ansicht:["heute","einstellungen","verlauf"][Math.floor(r()*3)]});lageAnwenden?.();zeichne()}
 const vorn=T.querySelector(".frage")||T.querySelector(".blatt")||T.querySelector(".teilen")||T,l=[...vorn.querySelectorAll("[data-tu]")].filter(b=>!b.disabled&&!b.closest("[inert]"));if(!l.length){S=start();zeichne();continue}
 // Tasten, Zeiten und Felder öfter, sonst sind die Blätter gleich wieder zu
 const g=b=>({taste:4,feld:3,vor:4,abbrechen:.1,blattzurueck:.2,tab:.4,teilen:0})[b.dataset.tu]??1,s=l.reduce((a,b)=>a+g(b),0);let q=r()*s,b=l.find(b=>(q-=g(b))<0)||l[0];
 const da=T.dataset.b,vorher=merke(),frage=!!S.frage;if(r()<.3)vonSelbst[Math.floor(r()*4)]();sperrBis=0;b.click();
 if(S.blatt&&T.dataset.b===da&&vorher.size){zahl.blatt++;const nachher=merke();for(const [n,alt] of vorher){const neu=nachher.get(n);if(!neu||neu.length!==alt.length)continue;alt.forEach((k,j)=>{if(neu[j]===k){zahl.geblieben++;if(n.startsWith("taste"))zahl.taste++}else if(neu[j].WO!==k.WO)zahl.umgebaut++;else getauscht[da+": "+n]=(getauscht[da+": "+n]||0)+1})}}
 if(i%7===0){const w=wieNeu();if(w)anders.push(i+" "+name(b)+": "+String(w).slice(0,260))}}
pruefe(KLICKS+" Klicks, "+zahl.blatt+" Mal im selben Blatt gemalt","kein Knopf ausgetauscht, den es noch gibt",Object.keys(getauscht).length?JSON.stringify(getauscht).slice(0,900):zahl.geblieben+" Knöpfe geblieben, davon "+zahl.taste+" Tasten, "+zahl.umgebaut+" umgebaut",!Object.keys(getauscht).length&&zahl.taste>2000&&zahl.umgebaut<zahl.geblieben/500);
pruefe("das Bild","immer wie neu gemalt",anders.slice(0,3).join("\\n              ")||"wie neu",!anders.length);
`);
