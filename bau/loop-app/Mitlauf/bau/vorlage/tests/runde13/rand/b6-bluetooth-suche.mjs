// T21: „Ein neuer Sensor braucht rund 30 Minuten …“ steht beim erfolglosen Suchen dabei. Ist Bluetooth aus, steht dort STATTDESSEN „Bluetooth ist aus. …“
import { beweis } from './lauf.mjs';
await beweis('Bluetooth aus und „Neu suchen“', `
lage("bluetooth");k("tab","einstellungen");k("verbinden");k("suchen");await w(1700);const t=T.querySelector(".blatt .rumpf").innerText.replace(/\\s+/g," ");
pruefe("Blatt nach der Suche","„Bluetooth ist aus. …“ und nichts vom gerade gewechselten Sensor",t,t.includes("Bluetooth ist aus. Schalte es ein, dann sucht die App von selbst weiter.")&&!/Gerade gewechselt/.test(t));
`);
