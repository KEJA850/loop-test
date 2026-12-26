import { beweis } from './lauf.mjs';
await beweis('Pumpendosis liegt mitten in einer eingetragenen Pause: Die App merkt es nicht', `
lage("normal");pause(60);k("eintragen");tipp("45");k("feld","dosis");tipp("4");vor(20);k("fragen");const rat=glatt(S.frage.text);k("nein");k("abbrechen");k("ja");const w1=glatt(wieder(0)),f=mahl("45","4",20),t=glatt(f.titel+" / "+f.text);
pruefe("Pause seit 11:41, Dosis 12:21. Die App rät: „"+(rat.match(/Läuft sie schon.*?danach ein\\./)||[""])[0]+"“ Danach steht die Pause "+P().at(-1),"Rückfrage sagt, dass die Pumpe um 12:21 noch als pausiert drinsteht",t,/pausiert|Pause/.test(t));
lage("normal");mahl("45","4",20);k("fertig");pause(60);const w2=glatt(wieder(0));
pruefe("Andere Reihenfolge: Dosis 12:21 steht schon da, dann Pause ab 11:41 und „Läuft wieder“ mit Jetzt","Rückfrage nennt die Dosis von 12:21",w2,/12:21/.test(w2));`);
