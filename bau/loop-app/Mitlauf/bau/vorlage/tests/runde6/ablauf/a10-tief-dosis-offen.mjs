import { beweis } from './lauf.mjs';
await beweis('Zucker TIEF, Traubenzucker eintragen: App verlangt eine Dosis', `
lage("tief");k("eintragen");tipp("15");const t=T.querySelector(".blatt .aktion").innerText.replace(/\\s+/g," ");
pruefe("Sensor zeigt TIEF, Eintragen, 15 g getippt","Kein 'Noch offen: deine Dosis' ohne den Weg 'Nur Essen'","Reiter: "+S.art+" | "+t,S.art==="Nur Essen"||!/deine Dosis/.test(t)||/Nur Essen/.test(t));`);
