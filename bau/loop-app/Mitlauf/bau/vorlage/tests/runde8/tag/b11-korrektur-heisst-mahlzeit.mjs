import { beweis } from './lauf.mjs';
await beweis('Meldung „Deine Mahlzeit ist noch nicht eingetragen“, obwohl sie eine Korrektur angefangen hat', `
lage("normal");k("eintragen");k("art","Korrektur");tipp("1");k("art","Pumpe");k("pumpe","Pausiert");k("fragen");k("ja");pruefe("Korrektur 1 IE getippt, dazwischen Pumpe pausiert notiert","Deine Korrektur (oder: Deine Dosis) ist noch nicht eingetragen",S.meldung+" Gewählt ist: "+S.art,!/Mahlzeit/.test(S.meldung));`);
