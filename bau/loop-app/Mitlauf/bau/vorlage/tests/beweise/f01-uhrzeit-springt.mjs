import { beweis } from './lauf.mjs';
await beweis('Nach "Pumpe notiert" kommt die angefangene Eingabe verändert zurück', `
lage("normal");dosis("45","4");k("zeit","eintrag");k("vor","60");k("zeitok");
pruefe("Vorher: Mahlzeit steht auf 11:41","11:41",q("zeit","eintrag").innerText.replace(/\\s+/g," "),/11:41/.test(q("zeit","eintrag").innerText));
k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","0");k("zeitok");k("fragen");k("ja");
pruefe("Mahlzeit nach dem Notieren der Pumpe","Abgegeben 11:41, wie eingestellt",q("zeit","eintrag").innerText.replace(/\\s+/g," "),/11:41/.test(q("zeit","eintrag").innerText));
k("fragen");k("ja");const e=W.eintraege[0];
pruefe("Gespeicherte Uhrzeit","11:41",uhr(abs(e)),abs(e)===701);pruefe("Vergleich mit Loop bei Nachtrag","keiner, weil 60 Minuten her","Loop "+e.loop,e.loop==null);
lage("normal");k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Pumpe");k("pumpe","Pausiert");k("fragen");k("ja");
pruefe("Traubenzucker gegen Unterzucker nach dem Notieren der Pumpe","weiter Nur Essen, ohne Dosis",S.art+", "+(T.querySelector(".fehlt")?.innerText||"nichts offen"),S.art==="Nur Essen");`);
