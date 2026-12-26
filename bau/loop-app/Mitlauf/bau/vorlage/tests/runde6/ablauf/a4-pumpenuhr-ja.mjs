import { beweis } from './lauf.mjs';
await beweis('Falsches "Ja, dieselbe" bei der Pumpenuhr: die Berichtigung gilt erst ab jetzt', `
lage("sommer");k("pumpenuhr","ja");for(let i=0;i<24;i++)k("vor","+60");k("zeitok");
k("tab","einstellungen");k("pumpenuhrblatt");const seit=blattText();k("pumpenuhr","nein");const fragt=S.blatt==="zeit";
if(fragt){k("vor","+60");k("zeitok");pruefe("Seit wann ist mit dem falschen Ja vorbelegt","gestern 12:41",S.ziel+" "+S.vor,S.ziel==="andereseit"&&S.vor===1440);k("zeitok");}
const l=datenDatei().pumpenuhr,gilt=t=>[...l].reverse().find(x=>x.ab<=t).abstand;
pruefe("Pumpe ging nie wie das iPhone, 'Ja, dieselbe, seit gestern 12:41' war ein Fehltipp. Danach auf 'Nein, eine andere' berichtigt","App fragt, seit wann, oder nimmt das falsche Ja zurück","fragt nach der Zeit: "+(fragt?"ja":"nein"),fragt||gilt("2026-12-22T18:40:00"+ZONE)===IPHPLUS);
pruefe("Datei: Abstand der Pumpenuhr zur Mahlzeit gestern 18:40","0 (andere Zeit)",gilt("2026-12-22T18:40:00"+ZONE)+", Stände: "+l.map(x=>x.ab.slice(5,16)+"="+x.abstand).join(", "),gilt("2026-12-22T18:40:00"+ZONE)===IPHPLUS);`);
