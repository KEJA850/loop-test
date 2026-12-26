// Dieselbe Mahlzeit aus Versehen zweimal, dazwischen ein Nachtisch als „Nur Essen“: Die Frage nennt nur den Nachtisch, und das hängt von der Reihenfolge beim Eintippen ab
import { beweis } from './gemein.mjs';
await beweis('Dasselbe Essen nochmal, mit Nachtisch dazwischen', `
const nurEssen=(g,t)=>{S=start();zeichne();k("eintragen");k("art","Nur Essen");tipp(g);zeitSetzen(t);k("fragen");if(S.frage)k("ja")},nochmal=()=>{S=start();zeichne();k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");return fr()};
for(const [n,mach] of [["ohne Nachtisch",()=>{mahl("45","4",um(12,1));fertig()}],["Nachtisch 10 g um 12:21, danach eingetragen",()=>{mahl("45","4",um(12,1));fertig();nurEssen("10",um(12,21))}],["Nachtisch 10 g um 12:21, zuerst eingetragen",()=>{nurEssen("10",um(12,21));mahl("45","4",um(12,1));fertig()}]]){leer();mach();const f=nochmal();pruefe("45 g mit 4 IE um 12:01 steht schon da, dieselbe Mahlzeit um 12:41 nochmal. "+n,"Die Rückfrage nennt „Um 12:01 hast du schon 45 g mit 4,0 IE eingetragen … Steht schon alles drin“",f,/Um 12:01 hast du schon 45.g mit 4,0.IE eingetragen/.test(f)&&/Steht schon alles drin/.test(f))}
`);
