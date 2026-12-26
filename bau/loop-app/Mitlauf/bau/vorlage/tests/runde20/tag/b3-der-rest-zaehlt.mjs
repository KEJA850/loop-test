import { beweis } from '../../beweise/lauf.mjs';
await beweis('„Der Rest zählt nicht mehr als abgegeben.“ steht auch da, wenn alles abgegeben wurde und alles zählt', `
const sagt=()=>(T.querySelector(".fertig")||T.querySelector(".meldezeile")||{innerText:"-"}).innerText.replace(/\\s+/g," ");
// Weg 1: Pause 5 Minuten vor dem geplanten Ende, der Bolus war aber schon fertig. T14: „War er schon fertig, tippt sie die ganze Menge ein“
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("1");k("zeit","eintrag");k("vor","+60");k("vor","+60");k("zeitok");k("fragen");k("ja");k("fertig");
k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","+60");k("vor","+5");k("zeitok");k("fragen");k("ja");
const e=W.eintraege.find(e=>e.verz&&e.id>10);k("tab","verlauf");k("oeffne",e.id);k("abbruch");tipp("6");k("abbruchok");
pruefe("6 von 6 IE eingetragen","kein Wort von einem Rest, der nicht zählt",sagt()+" | im Eintrag "+z(e.du)+" IE, geplant "+z(e.geplant[0])+" IE",!/Rest zählt nicht/.test(sagt()));
// Weg 2: Abbruch beim falschen Bolus eingetragen, zurück auf die ganze Menge
lage("normal");k("tab","verlauf");k("oeffne","5");k("abbruch");tipp("4");k("zeit","abbruch");k("vor","+60");k("zeitok");k("abbruchok");const m1=sagt();k("oeffne","5");k("abbruch");k("feld","menge");tipp("6");k("zeit","abbruch");k("vor","-60");k("zeitok");k("abbruchok");
pruefe("Zuerst 4 IE („"+m1+"“), dann auf 6 von 6 IE berichtigt","kein Wort von einem Rest, der nicht zählt",sagt()+" | im Eintrag "+z(eintrag(5).du)+" IE",!/Rest zählt nicht/.test(sagt()));`);
