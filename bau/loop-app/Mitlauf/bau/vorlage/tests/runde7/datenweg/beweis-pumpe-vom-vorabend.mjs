// Vergessene Pumpenänderung vom Vorabend nachtragen: „Weniger Basal, 0,40 IE/h, 8 h ab 22:41“, eingetragen am nächsten Tag. Der Beginn geht nur 6 Stunden zurück.
// node beweis-pumpe-vom-vorabend.mjs [vorlage.html]   Ausgang 1 = Fehler da
import { pathToFileURL } from 'node:url'; import { join, dirname } from 'node:path'; import { fileURLToPath } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url));
const { beweis } = await import(pathToFileURL(join(hier, '../../beweise/lauf.mjs')).href);
await beweis('Pumpenänderung vom Vorabend nachtragen', `
  k('eintragen'); k('art', 'Pumpe'); k('pumpe', 'Weniger'); tipp('0,40'); k('feld', 'dauer'); tipp('8'); k('zeit', 'eintrag');
  for (let i = 0; i < 14; i++) k('vor', '+60');
  const steht = T.querySelector('.zeitwahl b').innerText.replace(/\\s+/g, ' '), rat = T.querySelector('.rumpf .leise')?.innerText;
  k('zeitok'); k('fragen'); k('ja');
  const p = datenDatei().pumpe.at(-1);
  pruefe('Beginn und Ende in der Datei nach 14 mal „−1 h“', '2026-12-22T22:41 bis 2026-12-23T06:41', p.beginn.slice(0, 16) + ' bis ' + p.ende.slice(0, 16) + ' (Anzeige: ' + steht + ', Text darunter: ' + rat + ')', p.beginn.startsWith('2026-12-22T22:41'));
  k('tab', 'verlauf'); k('oeffne', W.eintraege.find(e => e.typ === 'Pumpe').id);
  pruefe('Beginn danach berichtigen', 'Knopf „Eintrag ändern“ da', q('aendern') ? 'da' : 'fehlt: ' + txt().match(/Vertippt\\?[^.]*\\./)?.[0], !!q('aendern') || p.beginn.startsWith('2026-12-22T22:41'));
`);
