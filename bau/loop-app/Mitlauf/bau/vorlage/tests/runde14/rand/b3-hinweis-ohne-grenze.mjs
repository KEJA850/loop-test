// Ihre Pumpe geht 4 bis 5 Minuten vor. Eingerichtet ist sie darum richtig mit „Nein, eine andere“ (abstand 65). Nach der Zeitumstellung stellt sie die Pumpe um und beantwortet danach den Hinweis auf „Heute“
import { beweis } from './lauf.mjs';
await beweis('Hinweis „Neue Uhrzeit am iPhone“: sagt er, ab wann es eine andere Uhrzeit ist?', `
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," "),R=/2 Minuten Unterschied/;
lage("normal");k("tab","einstellungen");k("pumpenuhrblatt");pruefe("Blatt „Uhr an der Pumpe“","nennt die Grenze",t(".blatt").slice(0,220),R.test(t(".blatt")));
lage("sommer");W.pumpenuhr={gleich:false,seit:null,abstand:65};zeichne();const h=t(".wichtig");pruefe("dieselbe Frage im Hinweis auf „Heute“","nennt die Grenze auch",h,R.test(h));
k("pumpenuhr","ja");k("zeitok");if(S.frage)k("ja");pruefe("(nur zur Ansicht) „Ja, dieselbe“ getippt, obwohl 5 Minuten Unterschied","-",JSON.stringify(datenDatei().pumpenuhr.map(x=>x.abstand)),true);
`);
