import { beweis } from './lauf.mjs';
await beweis('Loops Zahl am maximalen Bolus: Im Verlauf steht „Ohne Vergleich“, direkt unter Loops Balken', `

lage("normal");mahl("140","12");k("fertig");k("tab","verlauf");const t=T.querySelector(".liste button").innerText.replace(/\\s+/g," ");
pruefe("Zeile im Verlauf","nicht „Ohne Vergleich“, denn Loops Zahl steht da, es fehlt nur die Bewertung",t,!/Ohne Vergleich/.test(t));
`);
