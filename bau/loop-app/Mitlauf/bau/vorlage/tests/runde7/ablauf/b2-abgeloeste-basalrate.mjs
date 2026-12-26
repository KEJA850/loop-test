import { beweis } from './lauf.mjs';
await beweis('Eine Umstellung, die eine andere abgelöst hat, lässt sich nur notieren, solange die alte noch liefe', `
const vor=m=>{k("zeit","eintrag");while(S.vor<m)k("vor",m-S.vor>=60?"+60":"+5");k("zeitok");};
const weniger=(rate,h,m)=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp(rate);k("feld","dauer");tipp(h);vor(m);k("fragen");k("ja");};
const gesperrt=()=>[...T.querySelectorAll('[data-tu=fragen]')].some(b=>b.disabled);
// echte Lage: 11:26 Weniger 0,40 fuer 1 h (Plan bis 12:26). 12:11 'Insulinabgabe unterbrechen'. Sie notiert die Pause erst um 12:41
lage("normal");weniger("0,4","1",75);k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);
let t=blattText();pruefe("Weniger 11:26, 1 h. Um 12:11 an der Pumpe unterbrochen, notiert um 12:41","Lässt sich notieren, die alte endet um 12:11 (Handbuch: die temporäre Basalrate wird dabei abgebrochen)",gesperrt()?"gesperrt: "+(t.match(/Überschneidet.*?Dauer ein\\./)||[t])[0]:"geht",!gesperrt());
k("pumpe","Weniger");tipp("0");k("feld","dauer");tipp("0,5");t=blattText();pruefe("Dem Rat gefolgt: 'Weniger Basal' mit 0 IE/h und Dauer 0,5 h ab 12:11","Lässt sich notieren",gesperrt()?"gesperrt: "+(t.match(/Überschneidet.*?\\.(?= In der App)/)||[t])[0]:"geht",!gesperrt());
// Gegenprobe: dieselbe Reihenfolge, die alte liefe laut Plan noch
lage("normal");weniger("0,4","2",75);k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");vor(30);pruefe("Gegenprobe: Weniger 11:26 für 2 h, sonst alles gleich","geht",gesperrt()?"gesperrt":"geht",!gesperrt());`);
