import { beweis } from './lauf.mjs';
await beweis('Alter Eintrag nennt den heutigen maximalen Bolus statt den von damals', `
lage("normal");dosis("200","9");k("fragen");k("ja");k("fertig");const id=W.eintraege[0].id;
k("tab","einstellungen");k("werteblatt");k("wert","Maximaler Bolus");tipp("15");k("zeit","wert");k("zeitok");k("wertspeichern");k("ja");k("blattzurueck");k("tab","heute");k("oeffne",id);
pruefe("Loops Vorschlag war bei 10 IE begrenzt, danach Maximum auf 15 geändert","begrenzt durch 10 IE",T.querySelector(".satz").innerText+" Loops Zahl daneben: "+z(eintrag(id).loop)+" IE",/von 10\\s?IE/.test(T.querySelector(".satz").innerText));`);
