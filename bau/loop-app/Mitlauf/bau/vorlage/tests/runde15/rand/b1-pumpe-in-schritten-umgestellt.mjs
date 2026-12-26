// Reise: Die Pumpe ging 6 Stunden anders als das iPhone (so notiert, ein Stand ab Testbeginn). Sie stellt sie in Schritten um, zuerst um 3 Stunden, und trägt es ein.
// Sie hat gerade umgestellt, also muss „Seit wann ist das so?“ auf jetzt stehen. Ein Tipp auf „Übernehmen“ darf die Zeit davor nicht verschieben
import { beweis } from './lauf.mjs';
await beweis('Pumpe in Schritten umgestellt', `
for(const [wie,alt,neu] of [["6 Stunden zurück, jetzt noch 3 Stunden",60-360,"09:41"]]){
 lage("normal");W.pumpenuhr={gleich:false,seit:null,abstand:alt};S=start();zeichne();
 k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","nein");for(let i=0;i<12&&uhr(JETZT-S.vor)!==neu;i++)k("vor","-60");k("zeitok");
 const steht=S.vor===JETZT-TESTBEGINN?"Testbeginn":zeitText(S.vor);k("zeitok");if(S.frage)k("ja");
 const gestern=galt(W.uhrAlt,W.pumpenuhr.abstand,JETZT-1440);
 pruefe(wie+": „Seit wann ist das so?“ steht auf","Jetzt, 12:41",steht,steht==="Jetzt, 12:41");
 pruefe(wie+": nach einem Tipp auf „Übernehmen“ gilt gestern der Abstand",alt,gestern,gestern===alt)}
`);
