// „Uhr an der Pumpe notiert … Tipp dort danach auf ‚Vorzeitig beendet‘“ steht nur einmal da. Sperrt sich das iPhone, ist die Meldung weg
import { beweis } from './lauf.mjs';
await beweis('„Weniger“ läuft, Uhr an der Pumpe umgestellt und notiert, iPhone sperrt sich vor „Verstanden“', `
k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("3");k("zeit","eintrag");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");k("fragen");k("ja");
k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","ja");k("zeitok");
const m=()=>T.querySelector(".frage")?.innerText.replace(/\\s+/g," ")||"keine Meldung";pruefe("vor dem Sperren","Meldung mit „Vorzeitig beendet“",m(),/Vorzeitig beendet/.test(m()));
k("raus");k("sperren");k("rein");pruefe("nach dem Entsperren","Meldung ist noch da",m()+", „Weniger“ läuft in der App weiter bis "+uhr(ende(W.eintraege[0])),/Vorzeitig beendet/.test(m()));
`);
