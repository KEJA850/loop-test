import { beweis } from './lauf.mjs';
await beweis('Prozentwert, den der DASH nicht kennt, wird angenommen', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Weniger");k("prozent");tipp("33");k("feld","dauer");tipp("1");
pruefe("Weniger Basal um 33 %","gesperrt oder Hinweis: DASH nur in Schritten von 5 %","gesperrt: "+q("fragen").disabled+", Hinweis: "+(T.querySelector(".warn")?.innerText||"keiner"),q("fragen").disabled||!!T.querySelector(".warn"));`);
