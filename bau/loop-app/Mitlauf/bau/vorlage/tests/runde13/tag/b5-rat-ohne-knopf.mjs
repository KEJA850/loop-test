import { beweis } from './gemein.mjs';
await beweis('Vergessene Umstellung nachtragen: „zuerst auf ‚Vorzeitig beendet‘ tippen“, den Knopf gibt es dort nicht', `
leer();weniger("0,4","4",um(8,0));const id=neuest().id;weniger("1,4","1",um(11,0),{mehr:1});
S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");k("feld","rate");tipp("0,2");k("feld","dauer");tipp("1");zeitSetzen(um(9,0));k("fragen");const f=fr();k("nein");
const heute=()=>{S=start();zeichne();return q("laeuft")};const h=heute();const welche=laufend();oeffne(id);const da=!!q("laeuft",id)||(h&&welche&&welche.id===id);
pruefe("Weniger ab 08:00 (4 h), Mehr ab 11:00, jetzt Weniger ab 09:00 (1 h) nachtragen","Der genannte Knopf ist da oder die Frage nennt einen anderen Weg",f+" | Eintrag 08:00: "+bl(),!/zuerst auf „Vorzeitig beendet“/.test(f)||da);`);
