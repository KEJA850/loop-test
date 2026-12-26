// Verzögerter Bolus von 08:31, geplantes Ende 10:31, der Abbruch steht falsch um 11:11. Was erst nach 10:31 kam, kann ihn nicht abgebrochen haben: Rückfrage, Fenster und Blatt nennen es nicht. Was davor kam, nennen sie weiter
import { beweis } from './gemein.mjs';
await beweis('Nach dem geplanten Ende', `
const bolus=menge=>{lage("normal");leer();mahl("60","6",um(9,31),{verz:["3","2"]});const id=neuest().id;oeffne(id);k("abbruch");tipp(menge||"4,5");k("zeit","abbruch");uhrStellen(um(11,11));k("zeitok");k("abbruchok");oeffne(id);k("aendern");k("zeit","eintrag");uhrStellen(um(8,31));k("zeitok");k("fragen");k("ja");return id},E=id=>{oeffne(id);return bl()},PLAN="Der Abbruch steht um 11:11, geplant war das Ende schon um 10:31. Tipp im Eintrag auf „Abbruch berichtigen“.";
let id=bolus(),f=pausiert(um(10,51)),e=E(id);pruefe("Pause um 10:51","Rückfrage sagt nichts zum Bolus, der Eintrag nennt 10:31",f+" || "+e,!/08:31/.test(f)&&e.includes(PLAN)&&!/10:51/.test(e));
f=podNotiz(um(10,41));e=E(id);pruefe("dazu ein Podwechsel um 10:41","kein Fenster zum Bolus, der Eintrag nennt 10:31",f+" || "+e,!/08:31/.test(f)&&e.includes(PLAN)&&!/10:41/.test(e));
id=bolus();f=mahl("30","4",um(10,51),{verz:["2","1"]});fertig();e=E(neuest().id);pruefe("nächster verzögerter Bolus um 10:51","weder Rückfrage noch sein Eintrag nennen den von 08:31",f+" || "+e,!/08:31/.test(f+e));
id=bolus("6");pausiert(um(10,51));oeffne(id);k("abbruch");e=bl();pruefe("Blatt mit voller Menge, Pause um 10:51","gibt nicht der Pause die Schuld",e,!/10:51/.test(e));
id=bolus();f=pausiert(um(10,31));e=E(id);pruefe("Pause genau um 10:31","zählt nicht mehr",f+" || "+e,!/08:31/.test(f)&&e.includes(PLAN));
id=bolus();f=pausiert(um(10,26));e=E(id);pruefe("Pause um 10:26, da lief er noch","Rückfrage verlangt das Berichtigen, der Eintrag nennt die Pause",f+" || "+e,/Beim verzögerten Bolus von 08:31 steht der Abbruch erst um 11:11\\. Tipp danach in seinem Eintrag auf „Abbruch berichtigen“\\./.test(f)&&/Um 10:26 hat die Pause diesen Bolus abgebrochen/.test(e));
f=podNotiz(um(9,51));e=E(id);pruefe("dazu ein Podwechsel um 09:51","Fenster und Eintrag nennen den Podwechsel",f+" || "+e,/Damit ist dein verzögerter Bolus von 08:31 abgebrochen/.test(f)&&/Um 09:51 hast du den Pod gewechselt, damit war dieser Bolus schon abgebrochen/.test(e));
`);
