import { beweis } from '../../beweise/lauf.mjs';
await beweis('Tiefer Fingertest oder schnell sinkender Zucker, trotzdem ein Vorschlag ueber 0 IE', `
lage("alt");k("fingertest");tipp("45");k("fingerok");dosis("60","4");k("fragen");k("ja");
pruefe("60 g, 4 IE, Fingertest 45, Sicherheitsgrenze 80","Loop haette 0 IE vorgeschlagen",T.querySelector(".satz")?.innerText,W.eintraege[0].loop===0);
lage("sinkt");k("eintragen");k("art","Korrektur");tipp("0,5");k("fragen");k("ja");
pruefe("Korrektur 0,5 IE bei 80 und sinkt schnell, Grenze 80","Loop haette 0 IE vorgeschlagen",T.querySelector(".satz")?.innerText,W.eintraege[0].loop===0);`);
