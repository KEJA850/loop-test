// Alle Paare, die sich gegenseitig betreffen, in beiden Reihenfolgen eingetragen. Zeile: beginnt um 10:01, Spalte: beginnt um 10:31. „zuerst“ heißt hier nur, was sie zuerst eintippt.
// Danach müssen alle Einträge, Heute, Verlauf und Einstellungen in beiden Reihenfolgen Wort für Wort dasselbe sagen, und die zweite Rückfrage muss den Zusammenhang in beiden nennen:
//   offen    „Noch offen“ im Eintrag und eine Marke
//   vielleicht  ein Satz mit „War …“ oder „Hast du …“ im Eintrag und in der Rückfrage, nichts Offenes
//   Pod      in der Rückfrage und im Eintrag: Die Dosis kam bei einem verstopften Pod vielleicht nicht ganz an. Nichts Offenes
//   endet    die zweite Umstellung beendet die erste. Andersherum ist die lange gesperrt, die App nennt die andere, gekürzt geht es
//   sperrt   Eine Pause vor einer Umstellung geht nur als 100 %, der Weg steht da
//   wieder   (seit Runde 17) Danach läuft die Pumpe meist wieder: Rückfrage und Eintrag der Pause erinnern an „Läuft wieder“. Nichts Offenes
//   Essen    „War es dasselbe Essen?“ oder „schon 4,0 IE eingetragen“
//   -        betrifft sich nicht, nirgends ein Wort
// Aufgeteilt auf a1 (Dosen und Pausen), a3 (Umstellungen und Werte) und a4 (beide in derselben Minute), damit kein Teil zu lange dauert
import { beweis } from './gemein.mjs';
const T = `
              | Mahlzeit | Korrektur | verzögert | Pause  | Pause beendet | 100 %      | Weniger | Mehr   | Basalrate  | Insulin    | Pumpenuhr
Mahlzeit      | Essen    | Essen     | Essen     | Pod    | Pod           | Pod        | -       | -      | -          | -          | -
Korrektur     | Essen    | Essen     | Essen     | Pod    | Pod           | Pod        | -       | -      | -          | -          | -
verzögert     | Essen    | Essen     | offen     | offen  | offen         | vielleicht | -       | -      | vielleicht | vielleicht | vielleicht
Pause         | offen    | offen     | offen     | nie    | nie           | sperrt     | sperrt  | sperrt | wieder     | wieder     | wieder
Pause beendet | offen    | offen     | offen     | nie    | nie           | nie        | nie     | nie    | -          | -          | -
100 %         | vielleicht | vielleicht | vielleicht | endet | nie          | endet      | endet   | endet  | vielleicht | vielleicht | vielleicht
Weniger       | -        | -         | -         | endet  | nie           | endet      | endet   | endet  | vielleicht | vielleicht | vielleicht
Mehr          | -        | -         | -         | endet  | nie           | endet      | endet   | endet  | vielleicht | vielleicht | vielleicht
Basalrate     | -        | -         | -         | -      | -             | -          | -       | -      | nie        | -          | -
Insulin       | -        | -         | -         | -      | -             | -          | -       | -      | -          | nie        | -
Pumpenuhr     | -        | -         | -         | -      | -             | -          | -       | -      | -          | -          | nie
`.split('\n').filter(z => z.trim()).map(z => z.split('|').map(x => x.trim()));
export const tabelle = (titel, zeilen, gleicheMinute) => beweis('Tabelle Reihenfolge: ' + titel, `
const ZEILEN=${JSON.stringify(zeilen)},GLEICH=${!!gleicheMinute};
globalThis.MIT_PROZENT=1;const T=${JSON.stringify(T)};
const pump=(art,p,d)=>t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",art);if(p){tipp(p);k("feld","dauer");tipp(d)}zeitSetzen(t);if(q("fragen").disabled)return "GESPERRT "+T_akt();k("fragen");const f=fr();k("ja");return f},T_akt=()=>document.querySelector("#telefon .aktion").innerText.replace(/\\s+/g," ");
const ein=()=>{S=start({ansicht:"einstellungen"});zeichne()};
const E={"Mahlzeit":t=>{const f=mahl("45","4",t);fertig();return f},"Korrektur":t=>{const f=mahl("","2",t,{kor:1});fertig();return f},"verzögert":t=>{const f=mahl("60","6",t,{verz:["3","2"]});fertig();return f},"Pause":t=>pump("Pausiert")(t),"Pause beendet":t=>{const f=pump("Pausiert")(t);if(/GESPERRT/.test(f))return f;return f+" ++ "+wieder(um(11,1))},"100 %":pump("Weniger","100","1"),"Weniger":pump("Weniger","50","3"),"Mehr":pump("Mehr","20","3"),
 "Basalrate":t=>{ein();k("werteblatt");k("wert","Basalrate");k("feld","1");tipp("0,9");k("zeit","wert");uhrStellen(t);k("zeitok");k("wertspeichern");const f=fr();k("ja");return f},
 "Insulin":t=>{ein();k("insulinblatt");k("insulin","Lyumjev");uhrStellen(t);k("zeitok");const f=fr();k("ja");return f},
 "Pumpenuhr":t=>{ein();k("pumpenuhrblatt");k("pumpenuhr","nein");k("vor","-60");k("zeitok");uhrStellen(t);k("zeitok");const f=fr();if(S.frage)k("ja");return f}};
const kurz={"100 %":pump("Weniger","100","0,5"),"Weniger":pump("Weniger","50","0,5"),"Mehr":pump("Mehr","20","0,5")},pumpe=x=>["Pause","Pause beendet","100 %","Weniger","Mehr"].includes(x);
const sauber=t=>t.replace(/ Vorzeitig beendet /g," ");      // den Knopf gibt es nur, wenn nichts anderes die Umstellung beendet hat
const bild=ohneKnopf=>{const o=[];const l=[...W.eintraege].sort((a,b)=>abs(b)-abs(a)||name(a).localeCompare(name(b))).map(e=>e.id);for(const id of l){oeffne(id);o.push(["Eintrag "+name(eintrag(id)),bl()])}S=start();zeichne();o.push(["Heute",txt()]);k("tab","verlauf");o.push(["Verlauf",txt()]);k("tab","einstellungen");o.push(["Einstellungen",txt()]);return o.map(([n,t])=>[n,ohneKnopf?sauber(t):t])};
const SATZ={offen:/abgebrochen|als pausiert (drin|notiert)|mit der Pumpe eingetragen/,vielleicht:/War die Pumpe (da )?pausiert|Hast du (die Pumpe )?dafür/,Pod:/Pod verstopft oder ausgefallen/,endet:/Damit endet/,wieder:/Läuft (sie jetzt|die Pumpe seitdem) wieder, tipp danach auf der Seite Heute auf „Läuft wieder“/,Essen:/schon .* eingetragen/};
const alleSaetze=/abgebrochen|als pausiert|mit der Pumpe eingetragen|War die Pumpe|Hast du (die Pumpe )?dafür|Pod verstopft|Damit endet|schon .* eingetragen|Überschneidet/;
let paare=0;for(const [x,...z] of T.slice(1).filter(z=>ZEILEN.includes(z[0])))z.forEach((soll,i)=>{const y=T[0][i+1];if(soll==="nie")return;paare++;const A=um(10,1),B=um(10,31),mangel=[];
 leer();E[x](A);const f1=E[y](B),b1=bild(soll==="endet");
 leer();const g=E[y](B);let f2=E[x](A);if(/GESPERRT/.test(f2)){if(soll==="endet"){if(!/Überschneidet sich mit/.test(f2))mangel.push("gesperrt ohne Grund: "+f2);f2=kurz[x](A)}else if(soll!=="sperrt")mangel.push("gesperrt: "+f2)}
 if(soll==="sperrt"){if(!/Überschneidet sich mit.*Eine frühere Pause trägst du als „Weniger Basal“ um 100/.test(f2))mangel.push("Weg fehlt: "+f2);if(!SATZ.endet.test(f1))mangel.push("vorwärts: "+f1)}
 else{const b2=bild(soll==="endet");b1.forEach(([n,t],j)=>{if(!b2[j]||b2[j][1]!==t)mangel.push(n+" anders: "+t+" ### "+(b2[j]?.[1]||"fehlt"))});if(b1.length!==b2.length)mangel.push("Zahl der Einträge");
  const alles=b1.slice(0,-3).map(q=>q[1]).join(" ");if(/Noch offen/.test(alles)!==(soll==="offen"))mangel.push("offen im Eintrag: "+alles);if(/klären|noch eintragen|berichtigen/.test(b1.at(-3)[1]+b1.at(-2)[1])!==(soll==="offen"))mangel.push("Marke: "+b1.at(-3)[1]);const pod=["Mahlzeit","Korrektur","verzögert"].includes(x)&&["Pause","Pause beendet","100 %"].includes(y);if(/War der Pod da verstopft/.test(alles)!==pod||pod&&soll==="Pod"&&/nichts mehr zu tun/.test(b1.find(q=>q[0].startsWith("Eintrag "+(x==="Korrektur"?"Korrektur":"Mahlzeit")))[1]))mangel.push("Satz zum Pod im Eintrag: "+alles);if(/Läuft die Pumpe seitdem wieder, tipp auf der Seite Heute auf „Läuft wieder“/.test(alles)!==(soll==="wieder"))mangel.push("Satz zu „Läuft wieder“ im Eintrag: "+alles);if(SATZ.vielleicht.test(alles)!==(soll==="vielleicht"))mangel.push("Satz im Eintrag: "+alles);
  for(const [n,f] of [["vorwärts",f1],["nachgetragen",f2]]){if(soll==="-"?alleSaetze.test(f):soll==="endet"&&n!=="vorwärts"?false:!SATZ[soll].test(f))mangel.push(n+", Rückfrage: "+f)}}
 pruefe(x+" 10:01, "+y+" 10:31",soll+(soll==="sperrt"?"":", beide Reihenfolgen gleich"),mangel.length?mangel.length+" Mängel: "+mangel[0].slice(0,900):"stimmt",!mangel.length)});
// Beides in derselben Minute: Auch da zählt nicht, was sie zuerst eintippt
const N=T[0].slice(1),stand=x=>["Basalrate","Insulin","Pumpenuhr"].includes(x);if(GLEICH)for(let i=0;i<N.length;i++)for(let j=i+1;j<N.length;j++){const x=N[i],y=N[j];if(pumpe(x)&&pumpe(y))continue;leer();E[x](um(10,31));E[y](um(10,31));const b1=bild();leer();E[y](um(10,31));E[x](um(10,31));const b2=bild(),d=b1.map(([n,t],i)=>b2[i]&&b2[i][1]===t?"":n+": "+t+" ### "+b2[i]?.[1]).filter(Boolean);pruefe(x+" und "+y+", beide 10:31","gleich",d.length?d[0].slice(0,900):"gleich",!d.length)}
pruefe("Paare geprüft","keins ausgelassen",paare,GLEICH||paare===T.slice(1).filter(z=>ZEILEN.includes(z[0])).flat().filter((s,i,a)=>s!=="nie").length-ZEILEN.length);
`);
