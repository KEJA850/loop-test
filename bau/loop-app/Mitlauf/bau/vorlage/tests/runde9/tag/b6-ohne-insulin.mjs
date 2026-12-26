import { beweis } from './lauf.mjs';
await beweis('Sensor ohne Werte, Fingertest 58 vor 20 Minuten, 15 g eingetippt: „Noch offen: deine Dosis“', `

lage("alt");k("fingertest");tipp("58");k("zeit","eintrag");for(let i=0;i<4;i++)k("vor","+5");k("zeitok");k("fingerok");k("eintragen");tipp("15");
const a=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
pruefe("Zeile über dem Knopf","zeigt den Weg „Nur Essen“",a,/Nur Essen/.test(a));
lage("bluetooth");k("eintragen");tipp("15");const c=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
pruefe("Bluetooth aus, kein Fingertest","zeigt den Weg „Nur Essen“",c,/Nur Essen/.test(c));
`);
