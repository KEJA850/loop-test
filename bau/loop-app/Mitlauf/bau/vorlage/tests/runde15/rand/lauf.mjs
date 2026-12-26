// Starter: zeigt erwartet und geliefert, Ausgang 1 bei Fehler. Vorlage als Argument
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), B = resolve(hier, '../../beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + `\nawait (async()=>{${code}})();erg`, process.argv[2] ? resolve(process.argv[2]) : standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
