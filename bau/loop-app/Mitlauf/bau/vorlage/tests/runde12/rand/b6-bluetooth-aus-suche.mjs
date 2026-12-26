// Bluetooth ist aus, „Neu suchen“: Das Blatt nennt den Grund nicht, obwohl die App ihn kennt
import { beweis } from './lauf.mjs';
await beweis('Kein Sensor gefunden, Bluetooth ist aus', `
lage('bluetooth');S=start({ansicht:'einstellungen'});zeichne();k('verbinden');k('suchen');await w(1800);const t=T.querySelector('.rumpf').innerText.replace(/\\s+/g,' ');
pruefe('Text im Blatt','sagt, dass Bluetooth aus ist',t,/Bluetooth ist aus|Bluetooth ein/.test(t));
`);
