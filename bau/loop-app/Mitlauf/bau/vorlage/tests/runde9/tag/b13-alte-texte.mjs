import { beweis } from './lauf.mjs';
await beweis('Alter Eintrag redet von jetzt: „Es ist noch kein Sensor verbunden“, obwohl er längst verbunden ist', `

lage("keinsensor");mahl("45","4");k("fertig");const id=W.eintraege[0].id;k("verbinden");k("suchen");await w(1800);const da=T.querySelector(".zucker")?.innerText.replace(/\\s+/g," ");k("oeffne",id);const b=blattText();
pruefe("Eintrag geöffnet, Heute zeigt „"+da+"“","Satz in der Vergangenheit",b.match(/Kein Vorschlag\\.[^.]*\\./)?.[0],!/Es ist noch kein Sensor/.test(b));
lage("lernt");mahl("45","4");k("fertig");k("oeffne",W.eintraege[0].id);const l=blattText();
pruefe("Eintrag vom ersten Tag, der Text steht auch an Tag 5 noch so da","ein Datum statt „morgen“",l.match(/Ab [^.]*\\./)?.[0],!/Ab morgen/.test(l));
`);
