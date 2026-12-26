import { beweis } from './lauf.mjs';
await beweis('Notiz mit früherer Uhrzeit bekommt den Zucker von jetzt', `
lage("normal");k("notiz");const f=T.querySelector("textarea");f.value="Die Kurve war komisch";f.dispatchEvent(new Event("input",{bubbles:true}));k("zeit","eintrag");for(let i=0;i<3;i++)k("vor","+60");k("zeitok");k("notizok");
const zeile=notizDatei().split("\\n").find(x=>/09:41 Uhr/.test(x)),dort=VERLAUF[(JETZT-180-(JETZT-350))/10];
pruefe("Aufgefallen: 09:41. Die Kurve auf Heute hat dort "+dort+" mg/dL","Zucker von 09:41, oder klar dazugeschrieben, dass es der Wert von 12:41 ist",zeile,!/Zucker: 122, stabil$/.test(zeile));`);
