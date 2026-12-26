// node fuzz.mjs [Startzahl] [Klicks] [''|tief|uhr|tiefuhr, dazu sprung: uhrsprung …] [vorlage.html]
import { readFileSync } from 'node:fs'; import { join } from 'node:path'; import { fuehreAus, hier, standard } from './chrome.mjs';
const seed = +(process.argv[2] || 1), klicks = +(process.argv[3] || 4000), profil = process.argv[4] || '', datei = process.argv[5] || standard;
const { wert, konsole } = await fuehreAus(readFileSync(join(hier, 'fuzz.js'), 'utf8').replace('function regeln() {', 'function regeln() { window.meine(merke);'), datei, readFileSync(join(hier, 'wie-neu.js'), 'utf8') + readFileSync(join(hier, 'regeln.js'), 'utf8') + `;window.FUZZ={seed:${seed},klicks:${klicks},profil:'${profil}'}`);
console.log(JSON.stringify({ seed, ...wert, konsole: [...new Set(konsole)].slice(0, 5) }, null, 1));
