// wie tests/beweise/lauf.mjs, aber mit eigenem Pfad: node X.mjs [vorlage.html]
import { readFileSync } from 'node:fs'; import { join, dirname } from 'node:path'; import { fileURLToPath } from 'node:url'; import { fuehreAus } from '../../beweise/chrome.mjs';
const hier = dirname(fileURLToPath(import.meta.url)), standard = join(hier, '..', '..', '..', 'vorlage.html');
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(hier, '..', '..', 'beweise', 'helfer.js'), 'utf8') + `\nawait (async()=>{${code}})();erg`, process.argv[2] || standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
