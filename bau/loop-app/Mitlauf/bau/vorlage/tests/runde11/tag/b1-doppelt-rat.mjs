import { beweis } from './lauf.mjs';
await beweis('Mahlzeit steht schon ganz drin und wird aus Versehen nochmal eingetragen: Wer der neuen Frage folgt, zählt das Insulin doppelt', `
lage("normal");mahl("45","4",40);k("fertig");const ie=()=>datenDatei().eintraege.filter(e=>+e.id>10&&!e.geloescht).reduce((s,e)=>s+(e.dosis||0),0);
k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");const f=glatt(S.frage.titel+" / "+S.frage.text);
const nennt=/Um 12:01[^/]*4,0 IE|4,0 IE[^/]*12:01/.test(f),sagt=/nicht nochmal|nicht noch einmal|nicht mehr ein|nichts mehr ein|doppelt|verwerfen|Abbrechen/i.test(f);
pruefe("Um 12:01 stehen 45 g und 4 IE drin. Um 12:41 vergessen und nochmal eingetragen","Die Frage nennt auch die 4,0 IE von 12:01 und sagt, was zu tun ist, wenn schon alles drinsteht",f,nennt&&sagt);
if(/tipp oben auf „Korrektur“/.test(f)&&!sagt){k("nein");k("art","Korrektur");k("fragen");const g=glatt(S.frage.titel+" / "+S.frage.text);k("ja");k("fertig");pruefe("Dem Rat gefolgt: zurück, „Korrektur“, Ja. Zweite Frage: "+g,"4 IE in der Datei, so viel war es wirklich",ie()+" IE in der Datei",ie()===4)}
lage("normal");mahl("45","4",20);k("fertig");k("eintragen");tipp("45");k("feld","dosis");tipp("4");vor(20);k("fragen");const h=glatt(S.frage.titel+" / "+S.frage.text);
pruefe("Dasselbe mit genau derselben Uhrzeit","Die Frage sagt, dass sie nichts mehr eintragen muss, wenn schon alles drinsteht",h,/nicht nochmal|nicht noch einmal|nicht mehr ein|nichts mehr ein|doppelt|verwerfen|Abbrechen/i.test(h));`);
