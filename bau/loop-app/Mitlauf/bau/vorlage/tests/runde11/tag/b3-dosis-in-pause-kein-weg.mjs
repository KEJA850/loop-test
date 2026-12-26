import { beweis } from './lauf.mjs';
await beweis('Dosis aus der Pumpe mitten in einer Pause: Die Frage sagt „stimmt das Ende der Pause nicht“, aber nicht, was zu tun ist. Danach steht „nichts mehr zu tun“', `
lage("normal");pause(60);wieder(0);k("eintragen");tipp("45");k("feld","dosis");tipp("4");vor(20);k("fragen");const f=glatt(S.frage.text);k("ja");const b=blattText();k("fertig");
pruefe("Pause 11:41 bis 12:41, Dosis 12:21, „Ja, mit der Pumpe“","Die Frage sagt, wie sie das Ende der Pause berichtigt (löschen und neu eintragen, wie bei „Überschneidet sich mit“)",f,/lösch|berichtig/i.test(f));
pruefe("Der Bildschirm danach. Pause in der Datei: "+P().at(-1),"nicht „In dieser App ist nichts mehr zu tun“, denn die Pause steht noch falsch drin",b.slice(-230),!/nichts mehr zu tun/.test(b));`);
