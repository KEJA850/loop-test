import { beweis } from './lauf.mjs';
await beweis('Uhr an der Pumpe: "Nein, eine andere" gilt erst ab jetzt, niemand fragt, seit wann', `
const uhren=()=>datenDatei().pumpenuhr.map(u=>u.abstand+" ab "+u.ab.slice(5,16));
const nein=n=>{k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","nein");while(60-S.vor!==n)k("vor",(60-S.vor)<n?"-60":"+60");k("zeitok");return S.blatt==="zeit"};
lage("normal");let fragt=nein(120);
pruefe("Pumpe steht seit dem Herbst auf Sommerzeit, sie merkt es am 5. Testtag: 'Nein, eine andere', 13:41","Die App fragt, seit wann","keine Frage, in der Datei: "+uhren().join(" | "),fragt);
// sie hat sich gestern bei der Uhrzeit vertippt und berichtigt es heute
lage("normal");W.uhrAlt=[{wert:60,bis:JETZT-1440,eingabe:JETZT-1440}];W.pumpenuhr={gleich:false,seit:JETZT-1440,abstand:0};zeichne();fragt=nein(120);
pruefe("Gestern falsch 11:41 eingestellt, heute berichtigt auf 13:41","Die App fragt, seit wann, vorbelegt mit gestern","keine Frage, in der Datei: "+uhren().join(" | "),fragt);
lage("normal");W.pumpenuhr={gleich:true,seit:JETZT-1440,abstand:60};zeichne();pruefe("Gegenprobe: gestern 'Ja, dieselbe' getippt","Die App fragt, seit wann",nein(120)?"fragt":"fragt nicht",S.blatt==="zeit");`);
