// Pumpenuhr: Hinweis „Neue Uhrzeit am iPhone“, an der Pumpe hat sich nichts geändert. Die App nimmt die Antwort als Berichtigung und schreibt die Zeit davor falsch um
import { beweis } from './lauf.mjs';
await beweis('Reise: Pumpe gestern auf Ortszeit gestellt (Abstand 0), heute zurück, Pumpe noch unverändert', `
const st=()=>datenDatei().pumpenuhr, gilt=(t)=>{const s=st().filter(x=>x.ab<=t);return s.at(-1).abstand};
// 1. Gestern in London die Pumpe auf 1 Stunde früher gestellt, so eingetragen
k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","nein");k("vor","+60");k("zeitok");
k("vor",JETZT-TESTBEGINN);for(let i=0;i<3;i++)k("vor","-1440");k("zeitok");
const vorher=st().length, g1=gilt(iso(JETZT-600));
pruefe("nach der Reise-Eingabe: Abstand um 02:41 heute früh","0",g1,g1===IPHPLUS);
// 2. Wieder daheim: Der Hinweis kommt. Die Pumpe zeigt noch die Zeit von London, die App stellt das schon richtig ein, sie tippt nur Übernehmen
W.lage="sommer";k("tab","heute");k("pumpenuhr","nein");
pruefe("alter Abstand ist schon eingestellt","11:41",T.querySelector(".zeitwahl b").innerText,/11:41/.test(T.querySelector(".zeitwahl b").innerText));
k("zeitok");
const g2=gilt(iso(JETZT-600));
pruefe("Abstand um 02:41 heute früh, an der Pumpe hat sich nichts geändert","0",g2,g2===IPHPLUS);
pruefe("Stände in der Datei nach „hat sich nichts geändert“","kein Stand mit 60 nach der Reise",st().map(x=>x.abstand+" ab "+x.ab.slice(5,16)).join(" | "),!st().slice(1).some(x=>x.abstand===IPH));
`);
