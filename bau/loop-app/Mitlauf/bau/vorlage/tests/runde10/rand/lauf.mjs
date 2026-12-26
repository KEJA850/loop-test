// Starter für die Beweise von „rand“, Runde 10: node <beweis>.mjs [vorlage.html] [Umbauplan.md]
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)); const B = resolve(hier, '../../beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
export const seite = process.argv[2] || standard;
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + `\nawait (async()=>{${code}})();erg`, seite);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
export async function zeig(code) { const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + '\n' + code, seite); console.log(typeof wert === 'string' ? wert : JSON.stringify(wert, null, 1)); if (konsole.length) console.log('KONSOLE', konsole); }
