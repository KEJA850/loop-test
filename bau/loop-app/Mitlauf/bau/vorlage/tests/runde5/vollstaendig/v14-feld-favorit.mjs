import { beweis } from './lauf.mjs';
await beweis('Lieblingsessen: Nach "Neues anlegen" und "Zurück" landen getippte Ziffern im Nichts', `
lage("normal");k("eintragen");k("essen");k("favneu");k("zuessen");k("essenok");
pruefe("Gewähltes Feld im Eintragen-Blatt","Kohlenhydrate",T.querySelector(".feld[aria-pressed=true]")?.innerText.replace(/\\s+/g," ")||"keins",!!T.querySelector(".feld[aria-pressed=true]"));
k("taste","4");k("taste","5");pruefe("45 getippt","45 g bei Kohlenhydrate",JSON.stringify({kh:S.kh,favg:S.favg}),S.kh==="45");`);
