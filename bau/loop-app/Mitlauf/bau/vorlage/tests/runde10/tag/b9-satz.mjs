import { beweis } from './lauf.mjs';
await beweis('Rat „Nur Essen“ steht mitten im Satz', `
lage("alt");k("eintragen");tipp("45");k("verz");const t=T.querySelector(".fehlt").innerText;pruefe("Sensor liefert nichts, 45 g, „Teil verzögert“ an, Rest leer","der Rat steht am Ende",t,!/Nur Essen“ und/.test(t));`);
