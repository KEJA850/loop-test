import { beweis } from './lauf.mjs';
await beweis('Eintrag über Mitternacht zurück auf vorgestern landet auf gestern', `
lage("normal");k("tab","verlauf");for(let i=0;i<2;i++){k("oeffne",6);k("aendern");k("zeit","eintrag");for(let j=0;j<6;j++)k("vor","+60");k("zeitok");k("fragen");k("ja")}
const vorher=zeitVon(abs(eintrag(6)));k("oeffne",6);k("aendern");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");
pruefe("Eintrag von "+vorher+" um eine Stunde zurückgestellt","vorgestern, 23:15 (so steht es in der Rückfrage: "+f.slice(0,80)+")",zeitVon(abs(eintrag(6))),zeitVon(abs(eintrag(6)))==="vorgestern, 23:15");`);
