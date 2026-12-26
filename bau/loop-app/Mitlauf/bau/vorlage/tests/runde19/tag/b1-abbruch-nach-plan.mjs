// Abbruch liegt nach dem Berichtigen des Beginns hinter dem geplanten Ende, und dazwischen steht eine Pause oder der nächste verzögerte Bolus: Der Eintrag nennt eine Ursache, die es nicht gewesen sein kann, und die verlangte Zeit lässt sich nicht wählen
import { beweis } from './gemein.mjs';
await beweis('Abbruch hinter dem geplanten Ende', `
const rest=t=>(t.match(/Noch offen:.*?(?=Abbruch berichtigen Eintrag|Eintrag ändern)/)||["(kein „Noch offen“)"])[0].trim();
for(const [was,tut] of [["Pause um 10:51",()=>pausiert(um(10,51))],["nächster verzögerter Bolus um 10:51",()=>mahl("30","4",um(10,51),{verz:["2","1"]})]]){
 lage("normal");leer();mahl("60","6",um(9,31),{verz:["3","2"]});const id=neuest().id;                                   // sie tippt 09:31 statt 08:31
 oeffne(id);k("abbruch");tipp("4,5");k("zeit","abbruch");uhrStellen(um(11,11));k("zeitok");k("abbruchok");tut();     // Abbruch 11:11, dazu das zweite Ereignis
 oeffne(id);k("aendern");k("zeit","eintrag");uhrStellen(um(8,31));k("zeitok");k("fragen");const f=fr();k("ja");oeffne(id);const e=rest(bl());
 k("abbruch");k("zeit","abbruch");k("vor","+5");const geht=uhr(JETZT-S.vor);
 pruefe(was+", Beginn von 09:31 auf 08:31 berichtigt, geplantes Ende damit 10:31, Abbruch 11:11","Rückfrage und Eintrag nennen beide das geplante Ende 10:31, nichts sagt, dass um 10:51 abgebrochen wurde","Rückfrage: "+f.split(" / ").find(s=>/Der Abbruch steht/.test(s))+" || Eintrag: "+e+" || Im Zeitblatt springt ein Tipp auf „−5“ von 11:11 auf "+geht+", 10:51 lässt sich nicht wählen",/geplant war das Ende dann schon um 10:31/.test(f)&&/geplant war das Ende schon um 10:31/.test(e)&&!/10:51/.test(e));
 if(/Bolus/.test(was)){oeffne(neuest().id);const t=bl();pruefe("Eintrag des späteren Bolus um 10:51","sagt nicht, dass er den ersten abgebrochen hat, der war um 10:31 fertig",t.slice(t.indexOf("Dafür gibt"),t.indexOf("Vorzeitig abgebrochen Eintrag ändern")),!/ist damit abgebrochen/.test(t))}}
`);
