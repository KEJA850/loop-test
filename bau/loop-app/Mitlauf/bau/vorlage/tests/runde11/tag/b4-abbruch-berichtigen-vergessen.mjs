import { beweis } from './lauf.mjs';
await beweis('Zweiter verzögerter Bolus nachgetragen: Die Frage verlangt „Abbruch berichtigen“, der nächste Bildschirm sagt „nichts mehr zu tun“', `
lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("4,5");k("abbruchok");
const f=glatt(verz("30","4","2","1",30)),b=blattText();k("fertig");const h=txt();k("oeffne",id);const e=blattText();
pruefe("Bolus 11:41, Abbruch 12:41 eingetragen, dann der vergessene Bolus von 12:11. Die Frage sagt: "+f,"Der nächste Bildschirm nennt den offenen Schritt, wie beim fehlenden Abbruch („Noch offen: …“)",b.slice(-260),!/Abbruch berichtigen/.test(f)||!/nichts mehr zu tun/.test(b));
pruefe("Im Eintrag von 11:41, der bis 12:41 lief, obwohl um 12:11 der nächste begann","ein Hinweis, dass der Abbruch zu spät steht",e.slice(60,420),!/Abgebrochen um 12:41/.test(e)||!/nichts mehr zu tun/.test(e));
k("abbrechen");pruefe("Vergleich: ohne eingetragenen Abbruch steht auf Heute","„Abbruch noch eintragen“ oder „Abbruch berichtigen“",(h.match(/Letzte Einträge.{0,220}/)||[""])[0],/Abbruch (noch eintragen|berichtigen)/.test(h));`);
