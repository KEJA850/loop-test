import { beweis } from '../../beweise/lauf.mjs';
await beweis('Gegen Unterzucker wieder aus: Essen bleibt auf schnell', `
lage("normal");k("eintragen");k("art","Nur Essen");tipp("45");pruefe("Vorher","normal",S.tempo,S.tempo==="normal");
k("hypo");k("hypo");pruefe("Nach Ein und wieder Aus","normal",S.tempo,S.tempo==="normal");
k("fragen");if(S.frage)k("ja");pruefe("Gespeichert, 45 g ohne Unterzucker","normal, 3 Stunden",W.eintraege[0].tempo+", gegen Unterzucker "+W.eintraege[0].hypo,W.eintraege[0].tempo==="normal");
lage("normal");k("eintragen");k("art","Nur Essen");k("hypo");k("art","Mahlzeit");tipp("60");k("feld","dosis");tipp("5");k("fragen");k("ja");
pruefe("Umgeschaltet auf Mahlzeit, 60 g","normal, 3 Stunden",W.eintraege[0].typ+" "+W.eintraege[0].g+" g, "+W.eintraege[0].tempo,W.eintraege[0].tempo==="normal");`);
