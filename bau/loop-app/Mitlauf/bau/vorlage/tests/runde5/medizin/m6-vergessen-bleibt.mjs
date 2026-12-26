import { beweis } from '../../beweise/lauf.mjs';
await beweis('Hinweis nichts eingetragen bleibt nach dem Eintragen stehen', `
lage("vergessen");const h=()=>T.querySelector(".wichtig")?.innerText.replace(/\\s+/g," ")||"kein Hinweis";
T.querySelector(".wichtig button").click();sperrBis=0;tipp("60");k("feld","dosis");tipp("5");k("fragen");k("ja");k("fertig");
pruefe("Auf Heute, letzter Eintrag","60 g und 5 IE stehen da",T.querySelector(".liste").innerText.replace(/\\s+/g," ").slice(0,60),W.eintraege[0].du===5);
pruefe("Hinweis danach","weg",h(),h()==="kein Hinweis");`);
