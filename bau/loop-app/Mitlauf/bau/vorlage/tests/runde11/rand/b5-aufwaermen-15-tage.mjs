// „Kein Sensor gefunden“ nennt für jeden neuen Sensor rund 30 Minuten. T21: 15-Tage-Sensor rund 62 Minuten.
import { beweis } from './lauf.mjs';
const lang = true;   // Umbauplan T21: beim 15-Tage-Sensor rund 62 Minuten
await beweis('Aufwärmzeit im Blatt „Kein Sensor gefunden“', `
lage('nichtda');k('suchen');await w(1700);const x=T.querySelector('.blatt').innerText.replace(/\\s+/g,' ').match(/Gerade gewechselt\\?[^.]*\\./)?.[0]||'kein Satz';
pruefe('T21 im Plan: ${lang ? '27 Minuten, beim 15-Tage-Sensor rund 62' : 'keine 62 Minuten mehr'}','der Satz passt auch zum 15-Tage-Sensor',x,${!lang}||!/30 Minuten/.test(x)||/Stunde|60|62|15.Tage/.test(x));
`);
