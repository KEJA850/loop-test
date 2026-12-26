// Alle Wege zur Pumpenuhr als Tabelle: was „Seit wann“ vorgibt, was danach gilt, und dass überall steht, was sie nur in der App tut. iPhone zeigt 12:41, 60 heißt gleiche Uhrzeit
// Regel: Ging die Pumpe um 15 Minuten oder mehr anders und zeigt sie jetzt um 15 Minuten oder mehr etwas anderes als vorher, hat sie gerade umgestellt, also „jetzt“, auch in Schritten auf einer Reise. Sonst berichtigt sie, also ab dem Beginn des letzten Stands
import { beweis } from '../tag/gemein.mjs';
const T = `
Weg           | Stand davor        | Antwort   | gefragt wird          | vorgewählt     | danach gilt gestern 12:00
Einrichtung   | noch keiner        | ja        | nichts                | -              | 60
Einrichtung   | noch keiner        | nein 1246 | nichts                | -              | 65
Einstellungen | 60 ab Testbeginn   | ja        | Umgestellt um         | 12:41          | 60
Einstellungen | 120 ab Testbeginn  | ja        | Umgestellt um         | 12:41          | 120
Einstellungen | 60 ab gestern 2141 | ja        | Umgestellt um         | gestern 21:41  | 0
Einstellungen | 60 ab Testbeginn   | nein 1341 | Seit wann ist das so? | Testbeginn     | 120
Einstellungen | 60 ab Testbeginn   | nein 1246 | Seit wann ist das so? | Testbeginn     | 65
Einstellungen | 65 ab Testbeginn   | nein 1251 | Seit wann ist das so? | Testbeginn     | 70
Einstellungen | 5 ab Testbeginn    | nein 1246 | Seit wann ist das so? | 12:41          | 5
Einstellungen | 120 ab Testbeginn  | nein 1236 | Seit wann ist das so? | 12:41          | 120
Einstellungen | 5 ab gestern 2141  | nein 1246 | Seit wann ist das so? | 12:41          | 0
Einstellungen | 65 ab gestern 0941 | nein 1251 | Seit wann ist das so? | gestern 09:41  | 70
Einstellungen | 46 ab Testbeginn   | nein 1246 | Seit wann ist das so? | Testbeginn     | 65
Einstellungen | 45 ab Testbeginn   | nein 1246 | Seit wann ist das so? | 12:41          | 45
Einstellungen | -300 ab Testbeginn | nein 0941 | Seit wann ist das so? | 12:41          | -300
Einstellungen | 0 ab Testbeginn    | nein 1146 | Seit wann ist das so? | Testbeginn     | 5
Hinweis       | 65 ab Testbeginn   | ja        | Umgestellt um         | 12:41          | 65
Hinweis       | 0 ab Testbeginn    | nein 1141 | nichts                | -              | 0
Hinweis       | 65 ab Testbeginn   | nein 1246 | nichts                | -              | 65
Hinweis       | 120 ab Testbeginn  | nein 1246 | nichts                | -              | 120
`.trim().split('\n').slice(1).map(z => z.split('|').map(x => x.trim()));
await beweis('Tabelle Pumpenuhr', `
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," ").trim(),AB="Bis 2 Minuten Unterschied ist es dieselbe.",NUR="An der Pumpe verstellst du dafür nichts.",falschSatz=/stell[^.]*(Uhrzeit|Uhr) der Pumpe[^.]* ein/;
for(const [weg,stand,antwort,gefragt,vor,gestern] of ${JSON.stringify(T)}){const mangel=[];
 if(weg==="Einrichtung"){document.querySelectorAll("#sprung button")[2].click()}else{lage(weg==="Hinweis"?"sommer":"normal");const [,a,wann]=stand.match(/^(-?\\d+) ab (.*)$/),seit=wann==="Testbeginn"?null:um(+wann.slice(8,10),+wann.slice(10))-1440;W.uhrAlt=seit==null?[]:[{wert:IPHPLUS,bis:seit,eingabe:seit}];W.pumpenuhr={gleich:+a===60,seit,abstand:+a+IPHPLUS};S=start();zeichne();if(weg==="Einstellungen")k("tab","einstellungen")}
 if(weg==="Hinweis"){if(!t(".wichtig").includes(AB))mangel.push("Hinweis ohne Grenze")}else{k("pumpenuhrblatt");const b=t(".blatt");if(!b.includes(AB)||!b.includes(NUR))mangel.push("Blatt ohne Grenze oder ohne „nichts verstellen“");if(falschSatz.test(b))mangel.push("klingt nach Verstellen: "+b.match(falschSatz)[0])}
 k("pumpenuhr",antwort.slice(0,antwort==="ja"?2:4));
 if(antwort!=="ja"){const b=t(".blatt");if(!b.includes(NUR))mangel.push("Uhrzeitwahl ohne „nichts verstellen“");const ziel=um(+antwort.slice(5,7),+antwort.slice(7));S.vor=JETZT-ziel;zeichne();if(q("zeitok").disabled)mangel.push("gesperrt");k("zeitok")}
 const titel=S.blatt==="zeit"?t(".blattkopf h3"):"nichts",v=S.blatt==="zeit"?(S.vor===JETZT-TESTBEGINN?"Testbeginn":t(".zeitwahl b")):"-";if(titel==="Seit wann ist das so?"&&!/Hast du die Pumpe umgestellt, wähl die Zeit.*War es nie anders, nimm „Testbeginn“/.test(t(".blatt")))mangel.push("„Seit wann“ ohne Erklärung");
 if(S.blatt==="zeit")k("zeitok");if(S.frage)k("ja");const g=galt(W.uhrAlt,W.pumpenuhr.abstand,720-1440)-IPHPLUS,jetzt=IPH+(antwort==="ja"?0:um(+antwort.slice(5,7),+antwort.slice(7))-JETZT);if(W.pumpenuhr.abstand!==jetzt)mangel.push("jetzt gilt "+W.pumpenuhr.abstand+" statt "+jetzt);
 pruefe(weg+", "+stand+", "+antwort,gefragt+", "+vor+", gestern "+gestern,titel+", "+v+", gestern "+g+(mangel.length?" | "+mangel.join(", "):""),titel===gefragt&&v===vor&&String(g)===gestern&&!mangel.length)}
`);
