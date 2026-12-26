import { beweis } from './lauf.mjs';
await beweis('Ganzer Bolus verzögert und gleich abgebrochen, abgegeben 0 IE: Die App nimmt die 0 nicht und sagt „Noch offen: die Menge“', `
lage("normal");verz("40","4","4","2",5);k("fertig");k("oeffne",W.eintraege[0].id);k("abbruch");tipp("0");const t=blattText();pruefe("4 IE, davon 4 später. Getippt: 0","0 IE geht, oder ein Satz, wie es geht (Eintrag ändern, Nur Essen)",(t.match(/0 IE Noch offen: die Menge/)||["geht"])[0]+", Speichern gesperrt: "+q("abbruchok").disabled,!q("abbruchok").disabled||!/Noch offen: die Menge/.test(t));`);
