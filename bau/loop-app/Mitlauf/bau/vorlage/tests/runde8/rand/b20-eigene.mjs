// Ersatz für sechs Beweise, die auch den Umbauplan lasen: hier nur der Teil an der Vorlage
import { beweis } from './lauf.mjs';
await beweis('Hinweise, Vorbelegung, leeres Blatt, Bluetooth nicht erlaubt, aufwärmender Sensor, noch nie gesendet', `
const oben=()=>T.querySelector(".wichtig")?.innerText.replace(/\\s+/g," ")||"";
const liste=[...wichtig.toString().matchAll(/^\\s*(?:const h = \\{ )?(\\w+): \\[["\\u0060]/gm)].map(m=>m[1]).join();
pruefe("Reihenfolge der Hinweise","was eine Antwort braucht vor dem, was stehen bleibt",liste,liste==="bluetooth_aus,bluetooth_verboten,uhr_falsch,aenderung_fehlt,uhr_neu,laeuft_bald_ab,zucker_steigt,senden,update,mitteilungen_aus"&&liste===RANG.join());
lage("normal");S=start({ansicht:"einstellungen"});zeichne();k("pumpenuhrblatt");k("pumpenuhr","nein");k("vor","-60");k("zeitok");pruefe("Seit wann, beim ersten Mal","Testbeginn",String(JETZT-S.vor),JETZT-S.vor===TESTBEGINN);k("zeitok");
S=start({ansicht:"einstellungen"});zeichne();k("pumpenuhrblatt");k("pumpenuhr","nein");k("zeitok");S.vor=1440;zeichne();k("zeitok");
const u=datenDatei().pumpenuhr, gilt=z=>[...u].reverse().find(x=>x.ab<=z).abstand;pruefe("Beginn später berichtigt, auf gestern","davor 60, danach 120",JSON.stringify(u),gilt("2026-12-21T12:00")===IPH&&gilt("2026-12-23T00:00")===IPH+60);
lage("sommer");k("pumpenuhr","ja");pruefe("Umgestellt um","jetzt",String(S.vor),S.vor===0);
for(const [n,b,voll] of [["Eintragen","eintragen",()=>tipp("4")],["Fingertest","fingertest",()=>tipp("6")]]){lage("alt");k(b);TU.sperren();TU.rein();zeichne();const leer=S.blatt;k(b);voll();TU.sperren();TU.rein();zeichne();pruefe(n+": leer und angefangen verlassen","leer ist weg, angefangen ist da",leer+" / "+S.blatt,!leer&&!!S.blatt)}
lage("gesperrt");pruefe("Bluetooth nur für Loop Test nicht erlaubt","eigener Text, Dexcom nicht betroffen, Blick in die Dexcom-App bleibt",oben()+" | "+T.querySelector(".zucker").innerText,/darf Bluetooth nicht benutzen/.test(oben())&&/Dexcom-App und deine Pumpe sind nicht betroffen/.test(oben())&&/Schau in die Dexcom-App/.test(txt()));
lage("waermt");const h=txt();TU.sperren();zeichne();const sp=T.innerText;TU.rein();S=start({ansicht:"einstellungen"});zeichne();k("verbinden");k("suchen");await w(1700);pruefe("Neuer Sensor wärmt auf","Heute sagt es, keine Meldung, Suche sagt nicht „Kein Sensor gefunden“",h.slice(0,90)+" | "+blattText().slice(0,120),/wärmt auf, erster Wert gegen/.test(h)&&!/Keine Zuckerwerte/.test(sp)&&!/Schau in die Dexcom/.test(h)&&/wärmt auf/.test(blattText())&&!/Kein Sensor gefunden/.test(blattText()));
lage("senden");W.geteilt=null;zeichne();pruefe("Noch nie gesendet","Du hast noch nie gesendet.",oben(),/Du hast noch nie gesendet\\./.test(oben()));`);
