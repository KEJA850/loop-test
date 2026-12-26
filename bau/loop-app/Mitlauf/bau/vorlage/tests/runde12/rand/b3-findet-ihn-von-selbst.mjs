// Blatt „Sensor verbinden“ verspricht: „Diese App findet ihn dann von selbst.“ T21 sagt, dass das nicht immer stimmt und dann nur „Neu suchen“ hilft.
import { beweis } from './lauf.mjs';
await beweis('Sensorwechsel: Versprechen im Blatt', `
for(const l of ['keinsensor','normal','alt']){lage(l);S=start({ansicht:'einstellungen'});zeichne();k('verbinden');const t=T.querySelector('.rumpf').innerText.replace(/\\s+/g,' ');
pruefe('Lage '+l,'nennt auch den Weg, wenn es nicht von selbst klappt („Neu suchen“)',t,!/findet ihn dann von selbst/.test(t)||/Neu suchen/.test(t))}
`);
