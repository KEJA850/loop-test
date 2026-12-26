// Zahlen für T18a, gezählt statt geschätzt: Aktionen (TU), Blätter (jeder Name, den der Zustand „blatt“ annimmt, mit dem Teilen-Menü), Lagen (Auswahl „Situation ausprobieren“) und Sprungknöpfe
// node b2-zahlen-fuer-den-plan.mjs [vorlage.html]. Rot, wenn eine Aktion kein Knopf auslöst, ein Knopf keine Aktion hat oder ein Blatt leer bleibt
import { readFileSync } from 'node:fs'; import { resolve, dirname, join } from 'node:path'; import { fileURLToPath } from 'node:url'; import { beweis } from '../tag/gemein.mjs';
const datei = process.argv[2] ? resolve(process.argv[2]) : join(dirname(fileURLToPath(import.meta.url)), '../../../vorlage.html'), t = readFileSync(datei, 'utf8'), js = t.slice(t.indexOf('<script>'));
const blaetter = [...new Set([...js.matchAll(/blatt === "([a-z]+)"/g), ...js.matchAll(/blatt: "([a-z]+)"/g), ...js.matchAll(/auf\("([a-z]+)"/g), ...js.matchAll(/\.blatt = "([a-z]+)"/g), ...js.matchAll(/\[([^\]]*)\]\.includes\(s\.blatt\) \? teilen/g).flatMap?.(m => [...m[1].matchAll(/"([a-z]+)"/g)]) || []].map(m => m[1]))].sort();
const knoepfe = [...new Set([...js.matchAll(/data-tu="([a-zA-Z]+)"/g)].map(m => m[1]))], schalter = [...js.matchAll(/schalter\("([a-zA-Z]+)"/g)].map(m => m[1]);
await beweis('Zahlen für den Plan', `
const blaetter=${JSON.stringify(blaetter)},imText=${JSON.stringify([...knoepfe, ...schalter])},tu=Object.keys(TU),lagen=[...LAGE.options].length;
pruefe("Aktionen "+tu.length+", Blätter "+blaetter.length+", Lagen "+lagen+", Sprungknöpfe "+SPRUNG.length,"Blätter: "+blaetter.join(", "),imText.filter(x=>!TU[x]).join()||"jeder Knopf hat eine Aktion",!imText.some(x=>!TU[x])&&lagen===new Set([...LAGE.options].map(o=>o.value)).size);
`);
