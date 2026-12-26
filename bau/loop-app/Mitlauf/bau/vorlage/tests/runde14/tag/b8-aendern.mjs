import { beweis } from './gemein.mjs';
await beweis('Abbruch 19:40, Pause 19:36, danach nur die Gramm am Eintrag ändern', `
lage("normal");oeffne(5);k("abbruch");k("zeit","abbruch");uhrStellen(um(19,40)-1440);k("zeitok");tipp("4,5");k("abbruchok");
S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");uhrStellen(um(19,36)-1440);k("zeitok");k("fragen");k("ja");
oeffne(5);k("aendern");k("feld","kh");k("taste","weg");tipp("0");k("fragen");const f=fr();
pruefe("Rückfrage beim Ändern","kein „Abbruch berichtigen“",f,!/Abbruch berichtigen/.test(f));
`);
