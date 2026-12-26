import { beweis } from '../../beweise/lauf.mjs';
await beweis('Verzögerter Bolus: Die Zeile mit der Uhrzeit heißt „Abgegeben“, gemeint ist der Beginn. Trägt sie ihn nach dem Ende ein, steht das nirgends im Blatt', `
const zeile=()=>q("zeit","eintrag").innerText.replace(/\\s+/g," "),ok=t=>/[Gg]estartet|[Bb]eginn|Start/.test(t);
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("6");pruefe("Gegenprobe ohne „verzögert“","Abgegeben",zeile(),/Abgegeben/.test(zeile()));
k("verz");tipp("3");k("feld","std");tipp("2");pruefe("Eintragen, 3 von 6 IE über 2 Stunden","ein Wort für den Beginn, zum Beispiel „Gestartet“",zeile(),ok(zeile()));
k("zeit","eintrag");const b=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");pruefe("Blatt mit der Uhrzeit","sagt, dass der Beginn gemeint ist",b.slice(0,330),ok(b));
lage("normal");k("tab","verlauf");k("oeffne","5");k("aendern");pruefe("Eintrag ändern, verzögerter Bolus von gestern","ein Wort für den Beginn",zeile(),ok(zeile()));`);
