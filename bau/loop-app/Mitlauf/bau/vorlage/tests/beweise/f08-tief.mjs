import { beweis } from './lauf.mjs';
await beweis('Sensor zeigt TIEF, trotzdem ein Vorschlag über 0 IE', `
lage("tief");dosis("45","2");k("fragen");k("ja");
pruefe("Mahlzeit 45 g, 2 IE bei TIEF","Loop hätte 0 IE vorgeschlagen (Zucker unter der Sicherheitsgrenze)",T.querySelector(".satz")?.innerText,W.eintraege[0].loop===0);`);
