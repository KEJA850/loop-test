import { beweis } from './lauf.mjs';
await beweis('Beim Wechsel der Art gehen getippte Angaben ohne Rückfrage verloren', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("2");k("art","Mahlzeit");tipp("45");k("feld","dosis");tipp("4");k("fragen");let f=txt();k("ja");
pruefe("Pumpe Weniger 0,40 für 2 h getippt, danach Mahlzeit gespeichert","Pumpe gespeichert oder Hinweis, dass sie noch fehlt","Pumpeneintrag: "+(laufend()?"ja":"nein")+", Hinweis danach: "+(/Pumpe notiert|Pumpenänderung|noch nicht eingetragen|noch nicht notiert/.test(f+txt())?"ja":"nein")+", noch getippt: "+(S.rate||"nichts"),!!laufend()||/noch nicht/.test(f+txt()));
lage("normal");dosis("45","4");k("art","Korrektur");k("fragen");f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");
pruefe("45 g und 4 IE getippt, dann Korrektur gespeichert","Rückfrage sagt, dass die 45 g nicht gespeichert werden (so wie bei Nur Essen mit Dosis)",f,/45 g/.test(f));`);
