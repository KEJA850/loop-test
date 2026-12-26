// T17: „Ein leeres Blatt ist nach dem Verlassen der App zu. Gesichert wird erst, wenn sie etwas getippt, eine Umstellung gewählt oder die Uhrzeit geändert hat.“
import { beweis } from './lauf.mjs';
await beweis('„Eintragen“ nur geöffnet, dort „Lieblingsessen“ oder die Uhrzeit nur angeschaut, App verlassen, später wieder geöffnet', `
const zu=(n,f)=>{S=start();zeichne();f();k("raus");k("rein");pruefe(n,"Heute, kein Blatt offen",S.blatt?"Blatt „"+T.querySelector(".blattkopf h3").innerText+"“ ist offen":"Heute",!S.blatt)};
zu("nur Eintragen",()=>k("eintragen"));
zu("Eintragen, Lieblingsessen angeschaut",()=>{k("eintragen");k("essen")});
zu("Eintragen, Uhrzeit angeschaut",()=>{k("eintragen");k("zeit","eintrag")});
zu("Notiz, Uhrzeit angeschaut",()=>{k("notiz");k("zeit","eintrag")});
`);
