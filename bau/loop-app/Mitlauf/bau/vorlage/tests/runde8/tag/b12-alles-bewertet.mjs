import { beweis } from './lauf.mjs';
await beweis('Verlauf sagt „Alles bewertet.“, obwohl es nichts zu bewerten gab', `
lage("leer");mahl("45","4");k("fertig");k("tab","verlauf");const t=txt();pruefe("Erster Tag, eine Dosis ohne Vergleich, nichts bewertet","zum Beispiel: Noch nichts zu bewerten.",t.match(/Notiz (.*?) Heute/)[1]+" | beim Eintrag: "+(t.match(/Ohne Vergleich/)||[""])[0],!/Alles bewertet/.test(t));`);
