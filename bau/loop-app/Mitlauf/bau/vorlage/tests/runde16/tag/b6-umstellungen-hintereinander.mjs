// Zwei Umstellungen gleich hintereinander: Bis 4 Minuten Überschneidung kommen nur vom 5-Minuten-Raster. Die frühere endet dann beim Beginn der späteren, in der Datei überschneidet sich nichts, und „Vorzeitig beendet“ bleibt
import { beweis } from './gemein.mjs';
await beweis('Zwei Umstellungen gleich hintereinander', `
const paarOk=()=>{const p=datenDatei().pumpe.filter(x=>!x.geloescht).sort((a,b)=>a.beginn<b.beginn?-1:1);return p.every((x,i)=>!i||p[i-1].ende<=x.beginn)};
for(const [n,spaet,soll] of [["1 Minute",um(11,30),true],["4 Minuten",um(11,27),true],["5 Minuten",um(11,26),false],["6 Minuten",um(11,25),false]]){
 // frühere zuerst: 10:31 bis 11:31, dann die spätere
 lage("normal");leer();weniger("0,4","1",um(10,31));const id=neuest().id;let f=weniger("0,3","0,5",spaet);const da=!/GESPERRT/.test(f);if(da)oeffne(id);const b=da?bl():f;
 pruefe("Die spätere beginnt "+n+" vor dem Ende",soll?"geht, die frühere endet dort und behält ihren Knopf":"löst die frühere ab, die braucht keinen Knopf mehr",b.slice(0,300),da&&b.includes("10:31 bis "+uhr(spaet))&&!!q("laeuft",id)===soll&&paarOk());
 // spätere zuerst
 leer();weniger("0,3","0,5",spaet);f=weniger("0,4","1",um(10,31));const da2=!/GESPERRT/.test(f);if(da2)oeffne(neuest().id);const b2=da2?bl():f;pruefe("andersherum eingetippt, "+n,soll?"dasselbe":"bleibt gesperrt",b2.slice(0,300),da2===soll&&(!soll||b2.includes("10:31 bis "+uhr(spaet))&&!!q("laeuft",neuest().id)&&paarOk()));}
// Eine Pause, die 1 Minute zu spät endet
lage("normal");leer();pausiert(um(10,31));wieder(um(11,31));const f=weniger("0,4","1",um(11,30));pruefe("„Läuft wieder“ um 11:31, „Weniger“ ab 11:30","geht, nichts überschneidet sich",f,!/GESPERRT/.test(f)&&paarOk()&&W.eintraege.length===2);
// Löscht sie die spätere, gilt die frühere wieder bis zu ihrem eigenen Ende
lage("normal");leer();weniger("0,4","1",um(10,31));const a=neuest().id;weniger("0,3","0,5",um(11,27));oeffne(neuest().id);k("loeschen");k("ja");oeffne(a);pruefe("die spätere gelöscht","wieder 10:31 bis 11:31",bl().slice(0,200),bl().includes("10:31 bis 11:31"));
`);
