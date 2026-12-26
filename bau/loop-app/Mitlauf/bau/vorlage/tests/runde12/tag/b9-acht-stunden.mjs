import { beweis } from './lauf.mjs';
await beweis('tag-9: Bolus und Abbruch mit falschem Tag eingetragen, Beginn auf gestern stellen', `
lage("normal");W.eintraege=[];zeichne();mahl(45,"6",60,{verz:["3","2"]});fertig();k("tab","verlauf");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");k("zeit","abbruch");zeit(30);k("zeitok");tipp("4");k("abbruchok");
k("oeffne",id);k("aendern");vor(900);const a=T.querySelector(".aktion").innerText.replace(/\\s+/g," "),b=blattText();
pruefe("Meldung über dem grauen Knopf","ein Satz, der zum Abbruch passt und den Weg nennt, denn ein Feld „Dauer“ gibt es hier nicht",a+" || Felder: "+b.slice(b.indexOf("Kohlenhydrate"),b.indexOf("Essen wirkt")),!/halben Stunden/.test(a));
`);
