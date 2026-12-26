import { beweis } from './gemein.mjs';
await beweis('Pause und Abbruch sind dasselbe Ereignis, die Uhrzeit geht nur in 5er-Schritten: Die App verlangt trotzdem eine Berichtigung', `
lage("normal");oeffne(5);k("abbruch");k("zeit","abbruch");uhrStellen(um(19,40)-1440);const z1=JETZT-S.vor;k("vor","+5");const z2=JETZT-S.vor;k("vor","-5");k("zeitok");tipp("4,5");k("abbruchok");
S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");uhrStellen(um(19,36)-1440);const p1=JETZT-S.vor;k("vor","-5");const p2=JETZT-S.vor;k("vor","+5");k("zeitok");
pruefe("Wirklich war es 19:38. Wählbar beim Abbruch und bei der Pause","verschieden, also nie gleich","Abbruch "+uhr(z1)+" oder "+uhr(z2)+", Pause "+uhr(p1)+" oder "+uhr(p2),true);
k("fragen");const f=fr();k("ja");oeffne(5);const e=bl();pruefe("Rückfrage bei 4 Minuten Unterschied","kein „Abbruch berichtigen“",f.split(" / ").slice(0,2).join(" / "),!/Abbruch berichtigen/.test(f));pruefe("Eintrag danach","nicht offen",e,!/Noch offen/.test(e));
`);
