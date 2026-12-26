import { beweis } from './lauf.mjs';
await beweis('Dosis aus dem Pen lässt sich beim Ändern als verzögert speichern', `
lage("normal");dosis("45","4");k("fragen");k("ja","pen");k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("aendern");const knopf=!!q("verz");if(knopf){k("verz");tipp("2");k("feld","std");tipp("2");if(!q("fragen").disabled){k("fragen");k("ja")}}
pruefe("Pen-Eintrag ändern","kein verzögerter Teil möglich, ein Pen kann das nicht",extra(eintrag(id)),!(eintrag(id).pen&&eintrag(id).verz));`);
