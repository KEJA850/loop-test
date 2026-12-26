import { beweis } from './lauf.mjs';
await beweis('Frischer Fingertest eingetragen, trotzdem "Der letzte Zuckerwert ist älter als 15 Minuten"', `
lage("alt");k("fingertest");tipp("115");k("fingerok");dosis("45","4");k("zeit","eintrag");k("vor","+5");k("zeitok");k("fragen");k("ja");await w(450);
pruefe("Sensor ohne Werte. Fingertest 115 um 12:41, Dosis um 12:36 (vor 5 Minuten)","Vergleich, oder ein Grund, der stimmt",blattText(),!/älter als 15 Minuten/.test(blattText()));`);
