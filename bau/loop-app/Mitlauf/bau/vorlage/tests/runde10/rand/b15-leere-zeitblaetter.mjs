// rand-8 am jetzigen Stand: Insulin, "Gewechselt um" nur geöffnet, und Abbruch-Blatt leer
import { beweis } from './lauf.mjs';
await beweis('rand-8, weitere Blätter', `
const zu=n=>{k("raus");k("sperren");k("rein");const r=S.blatt?S.blatt+" "+(T.querySelector(".blattkopf h3")?.innerText||""):"zu";pruefe(n,"zu",r,r==="zu")};
lage("normal");k("tab","einstellungen");k("insulinblatt");k("insulin","Fiasp");zu("Insulin, Gewechselt um unverändert");
lage("normal");k("eintragen");tipp("50");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("2");k("fragen");k("ja");k("fertig");k("oeffne",W.eintraege[0].id);k("abbruch");zu("Abbruch-Blatt leer");`);
