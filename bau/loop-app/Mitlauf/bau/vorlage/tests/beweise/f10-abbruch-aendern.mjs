import { beweis } from './lauf.mjs';
await beweis('Abgebrochener verzögerter Bolus lässt sich nicht mehr ändern', `
lage("normal");k("tab","verlauf");k("oeffne",5);k("abbruch");k("zeit","abbruch");k("vor","+60");k("zeitok");tipp("3");k("abbruchok");let e=eintrag(5);
k("oeffne",5);k("aendern");k("feld","kh");tipp("50");
pruefe("Nur die Gramm von 62 auf 50 ändern (3,0 IE sofort, abgebrochen, nichts später)","speichern möglich","gesperrt: "+q("fragen").disabled+", "+(T.querySelector(".fehlt")?.innerText||"")+". Gespeichert ist: "+verzText(e.du,e.spaeter,e.std),!q("fragen").disabled);
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("2");k("fragen");k("ja");k("fertig");e=W.eintraege[0];k("oeffne",e.id);k("abbruch");tipp("3,5");k("abbruchok");
k("oeffne",e.id);k("aendern");k("feld","kh");tipp("50");
pruefe("Gleich nach dem Eintragen abgebrochen, dann Gramm ändern","speichern möglich","gesperrt: "+q("fragen").disabled+", "+(T.querySelector(".fehlt")?.innerText||"")+". Gespeichert ist: "+verzText(e.du,e.spaeter,e.std),!q("fragen").disabled);`);
