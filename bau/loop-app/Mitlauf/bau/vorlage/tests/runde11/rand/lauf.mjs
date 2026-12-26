// Starter wie tests/beweise/lauf.mjs: node <beweis>.mjs [Pfad zur vorlage.html]
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), B = join(hier, '..', '..', 'beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
export const helfer = readFileSync(join(B, 'helfer.js'), 'utf8');
export async function probe(code) { return fuehreAus(helfer + `\n${code}`, process.argv[2] ? resolve(process.argv[2]) : standard); }
export async function beweis(titel, code) {
  const { wert, konsole } = await probe(`await (async()=>{${code}})();erg`);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
