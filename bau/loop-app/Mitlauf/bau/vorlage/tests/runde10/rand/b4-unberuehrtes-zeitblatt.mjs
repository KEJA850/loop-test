// T17: „Gesichert wird erst, wenn sie etwas getippt, eine Umstellung gewählt oder die Uhrzeit geändert hat. Sonst käme das Blatt vom Morgen mittags mit der alten Uhrzeit wieder.“ Diese Blätter kommen trotzdem wieder
import { beweis } from './lauf.mjs';
await beweis('Blatt nur geöffnet, nichts geändert, iPhone gesperrt, später wieder geöffnet', `
const zu=(n,f)=>{f();k("raus");k("sperren");k("rein");pruefe(n,"Blatt ist zu",S.blatt?"wieder da: "+T.querySelector(".blattkopf h3").innerText+" "+(T.querySelector(".zeitwahl b")?.innerText||""):"zu",!S.blatt)};
const pause=()=>{lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja")};
zu("Eintragen",()=>{lage("normal");k("eintragen")});
zu("Läuft wieder",()=>{pause();k("laeuft")});
zu("Uhr an der Pumpe, Ja, dieselbe",()=>{lage("normal");k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","ja")});
`);
