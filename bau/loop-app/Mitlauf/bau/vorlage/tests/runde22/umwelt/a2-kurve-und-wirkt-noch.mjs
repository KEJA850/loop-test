// Echte Werte statt der erfundenen Kurve: Lücken, ein einzelner Wert, gar keiner, ein alter Wert, und „Wirkt noch“ unter null (Vertrag 4.1)
import { beweis } from './gemein.mjs';
await beweis('Kurve und „Wirkt noch“', `
const zk=()=>T.querySelector(".zucker").innerText.replace(/\\s+/g," "),J=761,bei=(kurve,zucker)=>{lage("normal");leer();W.kurve=kurve;W.zucker=zucker;S=start();zeichne()},pfad=()=>[...T.querySelectorAll(".kurve svg path")].map(p=>p.getAttribute("d")),teile=()=>pfad().join(" ").split("M").length-1,label=()=>T.querySelector(".kurve svg").getAttribute("aria-label"),kaputt=()=>/NaN|Infinity|undefined|null/.test(T.innerHTML);
const alle5=(a,b)=>Array.from({length:(b-a)/5+1},(_,i)=>[J-b+i*5,120+i%7]),W0={zustand:"wert",wert:122,pfeil:"→",wort:"stabil",zeit:J-1};
bei(alle5(0,345),W0);pruefe("alle 5 Minuten ein Wert","eine Linie bis fast zum rechten Rand",teile()+" "+kaputt(),teile()===1&&!kaputt());
bei([...alle5(120,345),...alle5(0,100)],W0);pruefe("20 Minuten ohne Wert","zwei Linien, dazwischen nichts",teile(),teile()===2&&!kaputt());bei([...alle5(115,345),...alle5(0,100)],W0);pruefe("15 Minuten ohne Wert","eine Linie",teile(),teile()===1);
bei([[J-300,140],...alle5(0,60)],W0);pruefe("ein einzelner Wert","als Punkt zu sehen",pfad().join(" ").slice(0,60),teile()===2&&/^M[\\d.,]+h0 M/.test(pfad().join(" ")));
bei([[J-3,130]],{...W0,wert:130,zeit:J-3});pruefe("nur ein Wert, vor 3 Minuten","„vor 3 Min.“, nichts kaputt",zk(),/vor 3 Min\\., Dexcom G7/.test(zk())&&!kaputt());
bei([],{zustand:"alt",letzter:{wert:96,zeit:J-400}});pruefe("Sensor schon lange weg, Kurve leer","Achsen ohne Linie, „Letzter Wert 96 vor 400 Min.“, Vorlesen sagt „Keine Werte“",label()+" | "+T.querySelector(".zucker").innerText.replace(/\\s+/g," "),!kaputt()&&!teile()&&/Keine Werte, letzter Wert 96 vor 400 Minuten/.test(label())&&/Letzter Wert 96 vor 400 Min\\./.test(zk()));k("tab","einstellungen");pruefe("dasselbe in den Einstellungen","„Letzter Wert vor 400 Min.“",txt().match(/Dexcom G7.{0,34}/)[0],/Letzter Wert vor 400 Min\\./.test(txt()));
bei([],{zustand:"waermt",erster:J+17});pruefe("wärmt auf, noch nie ein Wert","erster Wert gegen 12:58, nichts kaputt",zk(),/gegen 12:58/.test(zk())&&!kaputt());
for(const [w,p,soll] of [[69,"→","tief, stabil"],[70,"→","stabil"],[180,"↗","steigt"],[181,"↗","hoch, steigt"]]){bei(alle5(0,60),{...W0,wert:w,pfeil:p,wort:{"→":"stabil","↗":"steigt"}[p]});const g=T.querySelector(".zucker .lage").innerText.replace(/[^a-zäöü, ]/g,"").trim();pruefe(w+" "+p,soll,g,g===soll)}
// Schnell fallend, ohne Dosis: derselbe Rat, egal woher der Pfeil kommt
bei(alle5(0,60),{...W0,wert:130,pfeil:"⇊",wort:"sinkt sehr schnell"});k("eintragen");tipp("30");pruefe("Zucker fällt schnell, nur Gramm getippt","„Ohne Insulin? Dann oben „Nur Essen““",bl().match(/Noch offen.{0,80}/)?.[0],/Ohne Insulin\\? Dann oben „Nur Essen“/.test(bl()));
// Wirkt noch
const kv=f=>Array.from({length:25},(_,i)=>f(i/4)),ys=()=>[...T.querySelectorAll(".blatt .vergleich")[0].querySelectorAll("path")].flatMap(p=>p.getAttribute("d").match(/ -?[\\d.]+/g).map(Number)),linie=()=>+T.querySelector(".blatt .vergleich line").getAttribute("y1");
bei(alle5(0,60),W0);W.wirkt={insulin:-.4,essen:0,insulin_kurve:kv(h=>-.4+h*.2),essen_kurve:kv(()=>0)};zeichne();const h=txt();k("wirkt");pruefe("nach einer Pause unter null","−0,4 IE, die Linie bleibt im Bild, die Nulllinie wandert nach oben",h.match(/Wirkt noch.{0,20}/)[0]+" | "+Math.min(...ys())+" bis "+Math.max(...ys())+", null bei "+linie(),/-0,4 IE|−0,4 IE/.test(h)&&Math.min(...ys())>=11.9&&Math.max(...ys())<=78.1&&linie()<78&&!kaputt());
W.wirkt={insulin:2,essen:10,insulin_kurve:kv(h=>2*Math.max(0,1-h/6)),essen_kurve:kv(h=>10*Math.max(0,1-h/3))};zeichne();pruefe("normal","Nulllinie unten",linie(),linie()===78);
`);
