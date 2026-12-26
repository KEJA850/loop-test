// Zwei Umstellungen direkt hintereinander: „Mehr“ von 15:00 bis 16:00, danach „Weniger“ ab 16:00 (steht schon drin). Die Uhrzeit geht nur in 5er-Schritten, 15:00 gibt es nicht, nur 14:56 und 15:01.
import { beweis } from './gemein.mjs';
await beweis('Eine Minute Überschneidung kommt nur vom 5-Minuten-Raster, die App sperrt trotzdem', `
lage("normal");const steht=W.eintraege.find(e=>e.typ==="Pumpe");pruefe("Vorbedingung: steht schon drin","Weniger, gestern 16:00 bis 17:30",name(steht)+", "+spanne(steht),spanne(steht)==="16:00 bis 17:30");
const waehle=ziel=>{k("zeit","eintrag");uhrStellen(ziel);k("zeitok")};
k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("20");k("feld","dauer");tipp("1");waehle(-1440+um(15,1));
const wahl=uhr(JETZT-S.vor),zu=q("fragen").disabled,sagt=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
pruefe("Nächste Uhrzeit zu 15:00 gewählt","geht, denn bis 4 Minuten Unterschied ist dasselbe Ereignis (T14). Oder die Meldung sagt, dass die Uhrzeit um 5 Minuten verschoben werden kann",wahl+": "+(zu?"gesperrt, „"+sagt+"“":"geht"),!zu||/5 Minuten|früher|später wähl|andere Uhrzeit/.test(sagt.replace("Lösch zuerst die spätere","")));
// Dasselbe von der anderen Seite: Ende 17:18, die App bietet 17:20 an, die nächste Umstellung um 17:18 geht als 17:16
lage("normal");k("tab","verlauf");k("oeffne",7);k("laeuft",7);while(uhr(JETZT-S.vor)!=="17:20")k("vor","+5");k("zeitok");k("ja");k("tab","heute");k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("20");k("feld","dauer");tipp("1");waehle(-1440+um(17,16));
const zu2=q("fragen").disabled,sagt2=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
pruefe("„Weniger“ endete um 17:18 (gewählt 17:20), „Mehr“ begann gleich danach (gewählt 17:16)","geht",uhr(JETZT-S.vor)+": "+(zu2?"gesperrt, „"+sagt2+"“":"geht"),!zu2);
`);
