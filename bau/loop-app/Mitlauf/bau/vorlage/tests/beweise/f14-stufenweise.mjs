import { beweis } from './lauf.mjs';
await beweis('Uhrzeit in kleinen Schritten verschoben, alter Vergleich bleibt', `
lage("normal");k("oeffne",1);k("aendern");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");k("ja");
pruefe("Auf einmal 60 Minuten verschoben","kein Vergleich mehr","Loop "+eintrag(1).loop,eintrag(1).loop==null);
lage("normal");for(let i=0;i<4;i++){k("oeffne",1);k("aendern");k("zeit","eintrag");k("vor","+5");k("vor","+5");k("vor","+5");k("zeitok");k("fragen");k("ja")}
pruefe("Viermal 15 Minuten verschoben, jetzt "+uhr(abs(eintrag(1)))+" statt 10:42","kein Vergleich mehr","Loop "+eintrag(1).loop,eintrag(1).loop==null);`);
