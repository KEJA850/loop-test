import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'; import { join, resolve, dirname } from 'node:path'; import { tmpdir } from 'node:os'; import { spawnSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import { fuehreAus, standard, pcOrdner, hier as beweise } from '../../beweise/chrome.mjs';
export const hier = dirname(fileURLToPath(import.meta.url));
export const vorlage = resolve(process.argv[2] || standard), pc = resolve(process.argv[3] || pcOrdner);
const helfer = readFileSync(join(beweise, 'helfer.js'), 'utf8');
export const klicke = async code => (await fuehreAus(`${helfer}; let r; { ${code} } r`, vorlage)).wert;
export const python = (skript, daten) => { const o = mkdtempSync(join(tmpdir(), 'dw9-')); try { writeFileSync(join(o, 'a.json'), JSON.stringify(daten)); const p = spawnSync('python', ['-B', '-X', 'utf8', join(hier, skript), join(o, 'a.json'), pc], { encoding: 'utf8' }); return { text: (p.stdout + p.stderr).trimEnd(), aus: p.status }; } finally { rmSync(o, { recursive: true, force: true }); } };
