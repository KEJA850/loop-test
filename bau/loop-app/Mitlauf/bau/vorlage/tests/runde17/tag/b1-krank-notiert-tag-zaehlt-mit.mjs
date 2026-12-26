// „Krank“, „Sport“ oder „Alkohol“ als Notiz: Die App sagt nirgends, dass der Tag trotzdem beim Vergleich mitzählt
import { beweis } from './gemein.mjs';
await beweis('Notiz mit Art und „Besonderer Tag“', `
lage("normal");S=start({ansicht:"einstellungen"});zeichne();k("tipps");const tipp0=bl().match(/Krank [^.]*\\./)?.[0];
lage("normal");k("tab","verlauf");k("besonders","Heute");const erklaert=txt().match(/Sport, krank[^.]*\\.[^.]*\\./)?.[0];
for(const [art,wort] of [["krank","Krank"],["sport","Sport"],["alkohol","Alkohol"]]){lage("normal");k("notiz");k("notizart",art);zeitSetzen(um(7,41));k("zeit","notizende");uhrStellen(um(12,41));k("zeitok");const blatt0=bl();k("notizok");const danach=(S.frage?fr():"")+" "+(T.querySelector(".fertig")?.innerText||"");
 k("tab","daten");k("notizoeffne",W.notizen[0].id);const offen=bl();const d=datenDatei(),markiert=d.tage.some(t=>t.datum==="2026-12-23"),sagt=/Besonderer Tag|im Verlauf/.test(blatt0+danach+offen);
 pruefe(wort+" von 07:41 bis 12:41 notiert","Das Blatt oder die Meldung danach sagt, dass der Tag sonst mitzählt („Besonderer Tag“ im Verlauf), oder der Tag ist in der Datei markiert","Hinweis: "+(sagt?"ja":"nein")+", tage: "+JSON.stringify(d.tage)+", umstaende: "+d.umstaende.map(u=>u.art+" "+u.beginn.slice(11,16)+" bis "+u.ende.slice(11,16))+" | Meldung danach: "+danach.trim(),sagt||markiert)}
pruefe("Zum Vergleich: Was die App an zwei anderen Stellen verlangt","-",tipp0+" | Verlauf, erst nach dem Antippen: "+erklaert,true);
`);
