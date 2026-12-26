import { beweis } from './lauf.mjs';
await beweis('Alle sieben Pfeile: Zahl, Wort und Pfeil passen zur Kurve, überall gleich', `
const soll={steigt3:["⇈","steigt sehr schnell"],steigt2:["↑","steigt schnell"],steigt:["↗","steigt"],normal:["→","stabil"],sinkt1:["↘","sinkt"],sinkt:["↓","sinkt schnell"],sinkt3:["⇊","sinkt sehr schnell"],niedrig:["↘","sinkt"]};
const glatt1=t=>t.replace(/\\s+/g," ");
for(const [l,[pf,wo]] of Object.entries(soll)){lage(l);const w=werteReihe(),v=w.at(-1),d=(v-w.at(-2))/10,echt=d>=3?"⇈":d>=2?"↑":d>=1?"↗":d>-1?"→":d>-2?"↘":d>-3?"↓":"⇊",art=v<70?"tief, ":v>180?"hoch, ":"";
 const h=glatt1(T.querySelector(".zucker").innerText),a=T.querySelector(".kurve svg").getAttribute("aria-label"),nz=(k("notiz"),S.notiztext="x",zeichne(),k("notizok"),W.notizen.at(-1).zucker);k("raus");const ins=glatt1(T.querySelector(".insel").innerText),insa=T.querySelector(".insel").getAttribute("aria-label");k("sperren");const sp=glatt1(T.querySelector(".sperrkarte").innerText),spa=T.querySelector(".sperrkarte").getAttribute("aria-label");
 pruefe(l+": "+pf+" passt zum letzten Schritt von "+Math.round(d*10)+" mg/dL in 10 Minuten",echt,pf,echt===pf);
 pruefe(l+": Heute, Vorlesen, Notiz, Sperrbildschirm, oben",v+" mg/dL, "+art+wo+" "+pf,[h,a.split("jetzt ").pop(),nz,sp,spa,ins,insa].join(" | "),h.startsWith(v+" mg/dL, "+art+wo+" "+pf)&&a.includes("jetzt "+v+" Milligramm pro Deziliter, "+art+wo+".")&&nz===v+", "+art+wo&&sp.includes(v+" "+pf)&&spa.includes(v+", "+art+wo+".")&&ins.includes(v+" "+pf)&&insa.includes(v+", "+art+wo+"."));}
const an=[...LAGE.options].map(o=>o.textContent).join(" ");pruefe("Auswahl „Situation ausprobieren“","alle Pfeile außer →, der gehört zu „Alles normal“",an,["⇈","↑","↗","↘","↓","⇊"].every(p=>an.includes(p)));
lage("alt");pruefe("Letzter Wert","Zahl aus der Kurve",T.querySelector(".zucker").innerText+" | "+werteReihe().at(-1),T.querySelector(".zucker").innerText.includes("Letzter Wert "+werteReihe().at(-1)+" vor 23"));`);
