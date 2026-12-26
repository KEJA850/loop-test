// Derselbe Kern wie in a1 bis a4, aber mit zufälligen Lagen über drei Tage (welt.js): viele Einträge auf einmal, krumme Zeiten, Abbrüche, Dosen vom Pen, alles auch gestern und vorgestern
// node a5-gilt-in-zufallslagen.mjs [vorlage.html] [Startzahl] [Lagen]
import { beweis } from './gemein.mjs'; import { KERN } from './was-wirklich-gilt.mjs';
await beweis('Was wirklich gilt, in Zufallslagen', `
const F=4,nackt=s=>s.replace(/<br>/g," / ").replace(/<[^>]*>/g,""),f={},n={Lagen:0,Sätze:0};const merke=(w,i)=>{const o=f[w]||={n:0,b:[]};o.n++;o.b.push(i)};
${KERN}
const wurf=saatkorn(${+(process.argv[3] || 18)});for(let i=0;i<${+(process.argv[4] || 1500)};i++){zufallsWelt(wurf);n.Lagen++;spur.length=0;spur.push(...W.eintraege.map(e=>(e.verz?"verz "+e.std+"h"+(e.abbruch?" abgebr":""):e.art||e.typ)+(e.pen?" Pen":"")+" "+zeitVon(abs(e))+(e.typ==="Pumpe"?" bis "+(e.bis==null?"offen":zeitVon(e.bis)):"")),...W.umstaende.filter(u=>u.art==="pod"&&u.geloescht==null).map(u=>"Pod "+zeitVon(u.beginn)),...(W.werteAlt.Basalrate||[]).map(a=>"Basalrate "+zeitVon(a.bis)),...W.insulinAlt.map(a=>"Insulin "+zeitVon(a.bis)),...W.uhrAlt.map(a=>"Uhr "+zeitVon(a.bis)));pruefeStand()}
pruefe(JSON.stringify(n),"jeder Satz stimmt",Object.entries(f).sort((a,b)=>b[1].n-a[1].n).map(([w,o])=>w+": "+o.n+"x, zum Beispiel "+o.b.sort((a,b)=>a.length-b.length)[0].slice(0,1200)).join("\\n              ")||"stimmt",!Object.keys(f).length&&n["Sätze"]>1000);
`);
