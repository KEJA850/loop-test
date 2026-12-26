// Starter: zeigt erwartet und geliefert, Ausgang 1 bei Fehler. node <beweis>.mjs [vorlage.html]
import { pathToFileURL, fileURLToPath } from 'node:url'; import { join, dirname, resolve } from 'node:path'; import { readFileSync } from 'node:fs';
const hier = dirname(fileURLToPath(import.meta.url)), B = resolve(hier, '../../beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + '\n' + readFileSync(join(hier, 'mehr.js'), 'utf8') + '\n' + readFileSync(join(hier, 'welt.js'), 'utf8') + `\nawait (async()=>{${code}})();erg`, process.argv[2] ? resolve(process.argv[2]) : standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
