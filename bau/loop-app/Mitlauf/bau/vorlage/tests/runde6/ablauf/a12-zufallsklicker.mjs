// LIESMICH.md der Prüfungen: Unter „funde“ muss {} stehen. Startet den Zufallsklicker mit den Zahlen aus der Anleitung.
import { execFileSync } from 'node:child_process'; import { fileURLToPath } from 'node:url'; import { resolve } from 'node:path';
const fuzz = process.argv[3] ? resolve(process.argv[3]) : fileURLToPath(new URL('../../beweise/fuzz.mjs', import.meta.url));
const vorlage = resolve(process.argv[2] || fileURLToPath(new URL('../../../vorlage.html', import.meta.url)));
const e = JSON.parse(execFileSync(process.execPath, [fuzz, '1', '2500', '', vorlage], { encoding: 'utf8', timeout: 55000, maxBuffer: 1e8 }));
console.log('node beweise/fuzz.mjs 1 5000\n  erwartet:  funde {}\n  geliefert: ' + Object.entries(e.funde).map(([k, v]) => `${k} (${v.n}x)`).join(', '));
process.exitCode = Object.keys(e.funde).length ? 1 : 0;
