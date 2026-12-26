// T21: „wärmt auf“ steht auf Heute, dem Sperrbildschirm und im Suchblatt und geht vor „Sensor wird gesucht“. Im Suchblatt der Vorlage nicht
import { beweis } from './lauf.mjs';
await beweis('Neuer Sensor wärmt auf, Einstellungen, Dexcom G7', `
lage("waermt");k("tab","einstellungen");k("verbinden");const b=()=>T.querySelector(".geraet p").innerText.replace(/\\s+/g," ");
pruefe("Blatt geöffnet","Neuer Sensor wärmt auf",b(),/wärmt auf/.test(b()));k("suchen");pruefe("„Neu suchen“ getippt","Neuer Sensor wärmt auf",b(),/wärmt auf/.test(b()));
`);
