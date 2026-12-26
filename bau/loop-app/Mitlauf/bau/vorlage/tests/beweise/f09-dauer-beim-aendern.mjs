import { beweis } from './lauf.mjs';
await beweis('Beim Ändern wird eine unmögliche Dauer gespeichert', `
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("30");
pruefe("Neuer Eintrag, verteilt über 30 h","gesperrt","gesperrt: "+q("fragen").disabled,q("fragen").disabled);
lage("normal");k("oeffne",1);k("aendern");k("verz");tipp("2");k("feld","std");tipp("30");const zu=q("fragen").disabled;let f="";if(!zu){k("fragen");f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja")}
pruefe("Eintrag von 10:42 ändern, verteilt über 30 h","gesperrt wie beim neuen Eintrag","gesperrt: "+zu+", gespeichert: "+eintrag(1).std+" h. "+f,zu);`);
