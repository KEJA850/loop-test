// Hinweis „Dein Zucker steigt. Hast du etwas gegessen oder abgegeben?“ mit „Nein“ beantwortet: Die App sagt „Notiert.“, in keiner der zwei Dateien steht etwas davon.
// node beweis-notiert-aber-nichts-da.mjs [vorlage.html]   Ausgang 1 = Fehler da
import { pathToFileURL } from 'node:url'; import { join, dirname } from 'node:path'; import { fileURLToPath } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url));
const { beweis } = await import(pathToFileURL(join(hier, '../../beweise/lauf.mjs')).href);
await beweis('„Nein“ beim Hinweis auf vergessenes Essen', `
  const beide = () => JSON.stringify({ ...datenDatei(), zucker: 0 }) + notizDatei();
  lage('vergessen'); const vorher = beide(); k('hinweisweg'); const sagt = S.meldung, gleich = vorher === beide();
  pruefe('Meldung und Dateien passen zusammen', 'entweder steht es in einer Datei oder die App sagt nicht „Notiert.“', 'App sagt: ' + sagt + ' Dateien ' + (gleich ? 'unverändert' : 'geändert'), !gleich || !/Notiert/.test(sagt));
`);
