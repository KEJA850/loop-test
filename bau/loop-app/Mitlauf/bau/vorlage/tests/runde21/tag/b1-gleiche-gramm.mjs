// Zwei Essen mit gleich vielen Gramm: 30 g um 09:04 ohne Insulin, 30 g um 09:19 mit 3,0 IE. Sie trägt das von 09:04 nochmal ein, um 09:06.
// Nennt die Frage nur 09:19, antwortet sie ehrlich „Nein, anderes Essen“, und die 30 g stehen doppelt da
import { beweis } from './gemein.mjs';
await beweis('Dasselbe Essen bei gleich vielen Gramm', `
const da=()=>{lage("normal");leer();const ess=(g,d,t)=>{S=start();zeichne();k("eintragen");if(!d)k("art","Nur Essen");tipp(g);if(d){k("feld","dosis");tipp(d)}zeitSetzen(t);k("fragen");if(S.frage)k("ja");fertig()};ess("30","",um(9,4));ess("30","3",um(9,19));return ess},gramm=()=>W.eintraege.reduce((s,e)=>s+(e.g||0),0);
da();S=start();zeichne();k("eintragen");tipp("30");k("feld","dosis");tipp("3");zeitSetzen(um(9,6));k("fragen");let f=fr();k("ja");fertig();pruefe("neue Mahlzeit, 30 g und 3 IE um 09:06","die Frage nennt 09:04",f+" => mit „Ja“ stehen "+gramm()+" g da",/09:04/.test(f));
da();S=start();zeichne();k("eintragen");k("art","Nur Essen");tipp("30");zeitSetzen(um(9,6));k("fragen");f=fr();k("ja");pruefe("„Nur Essen“, 30 g um 09:06","die Frage nennt 09:04",f+" => mit „Nein, anderes Essen“ stehen "+gramm()+" g da",/09:04/.test(f));
const aend=(art)=>{const ess=da();ess("40",art==="Mahlzeit"?"3":"",um(9,6));oeffne(W.eintraege.find(e=>e.g===40).id);k("aendern");k("feld","kh");tipp("30");k("fragen");const f=fr();k("ja");return f};
for(const a of ["Mahlzeit","Nur Essen"]){f=aend(a);pruefe("„Eintrag ändern“, "+a+" um 09:06 von 40 auf 30 g","die Frage nennt 09:04",f+" => gespeichert "+gramm()+" g",/09:04/.test(f))}
`);
