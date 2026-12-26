// gemeinsamer Starter für die Beweise: zeigt erwartet und geliefert, Ausgang 1 bei Fehler
import { readFileSync } from 'node:fs'; import { join } from 'node:path'; import { fuehreAus, hier, standard } from './chrome.mjs';
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(readFileSync(join(hier, 'helfer.js'), 'utf8') + `\nawait (async()=>{${code}})();erg`, process.argv[2] || standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
