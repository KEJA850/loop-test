import { beweis } from './lauf.mjs';
await beweis('Warnung vor weiterer Dosis nennt nur eine von mehreren', `
lage("normal");dosis("45","4");k("fragen");k("ja");k("fertig");k("eintragen");k("art","Korrektur");tipp("1");k("fragen");k("ja");k("fertig");
dosis("45","4");k("fragen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");
pruefe("Um 12:41 stehen schon 4,0 IE und 1,0 IE drin, dieselbe Mahlzeit nochmal","beide Dosen oder die Summe 5,0 IE",f,/5,0 IE/.test(f)||(/sind schon.*4,0 IE/.test(f)&&/1,0 IE/.test(f)));`);
