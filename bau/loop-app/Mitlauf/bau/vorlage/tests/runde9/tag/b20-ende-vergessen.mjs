import { beweis } from './lauf.mjs';
await beweis('„Weniger“ früher beendet, vergessen, dann „Mehr“ notiert', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("4");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja");
k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("1,5");k("feld","dauer");tipp("1");k("fragen");const t=T.querySelector(".frage").innerText.replace(/\\s+/g," ");
pruefe("Rückfrage zu Mehr","fragt, ob Weniger schon früher zu Ende war",t,/War das schon früher zu Ende\\?.*Vorzeitig beendet/.test(t)&&!/Läuft wieder/.test(t));`);
