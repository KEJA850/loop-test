import { beweis } from '../../beweise/lauf.mjs';
await beweis('Zwei Anweisungen klingen nach Insulin statt nach einem Knopf: „nimm ‚Korrektur‘“ gleich nach einer Dosis und „ändere die Dosis danach“', `
const fr=()=>T.querySelector(".frage").innerText.replace(/\\s+/g," "),gut=t=>!/nimm „Korrektur“/.test(t)&&!/ändere die Dosis danach/.test(t);
lage("normal");W.eintraege=[];S=start();zeichne();k("eintragen");k("art","Nur Essen");tipp("60");k("zeit","eintrag");k("vor","+5");k("vor","+5");k("zeitok");k("fragen");
k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("fragen");pruefe("6 IE schon abgegeben, das Essen steht schon drin","sagt, dass ein Knopf gemeint ist, wie bei „Dann oben ‚Nur Essen‘“ im selben Blatt",fr(),gut(fr()));k("ja");k("fertig");
k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("fragen");pruefe("Dieselbe Mahlzeit nochmal","sagt, dass ein Knopf gemeint ist",fr(),gut(fr()));
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","+60");k("vor","+60");k("vor","+60");k("zeitok");k("fragen");k("ja");k("tab","verlauf");k("oeffne","1");k("aendern");k("feld","dosis");tipp("5");k("fragen");
pruefe("Eintrag ändern, die Pumpe ist als pausiert notiert","„ändere den Eintrag danach“",fr(),gut(fr()));`);
