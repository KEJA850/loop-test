import { beweis } from './lauf.mjs';
await beweis('Zuerst „Nur Essen“ 45 g, 10 Minuten später die Dosis dazu: Dieselben 45 g zählen doppelt, ohne Hinweis', `

lage("normal");k("eintragen");k("art","Nur Essen");tipp("45");k("zeit","eintrag");k("vor","+5");k("vor","+5");k("zeitok");k("fragen");
k("eintragen");k("art","Korrektur");const kor=T.querySelector(".blatt .feld").innerText.replace(/\\s+/g," ");k("abbrechen");
const f=mahl("45","4"),t=glatt(f.titel+" / "+f.text);
pruefe("Rückfrage zur Mahlzeit, 45 g stehen schon von 12:31 da. Beim anderen Weg steht: „"+kor+"“","weist auf die 45 g von 12:31 hin",t,/12:31/.test(t));
`);
