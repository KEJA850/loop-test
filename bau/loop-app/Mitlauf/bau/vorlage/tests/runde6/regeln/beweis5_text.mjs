// Grund bei 0 IE: Loop urteilt über das ENDE der Vorhersage, der Text sagt „bleibt“. Schon in der Vorlage stimmt er nicht:
// angezeigt werden 122 mg/dL, der Korrekturbereich geht von 100 bis 110.
// Aufruf: node beweis5_text.mjs <vorlage.html>. Ausgang 1 = Fehler da, 0 = weg.
import { pathToFileURL } from 'node:url'; import { join } from 'node:path';
const { beweis } = await import(pathToFileURL(join(import.meta.dirname, '../../beweise/lauf.mjs')).href);
await beweis('Text zu Loops 0 IE', `
for (const l of ["null2","null3"]) {
  lage(l); W.eintraege = W.eintraege.filter(e => e.id <= 10);
  const z = lies(Z().g), b = W.werte["Korrekturbereich"].map(x => lies(x[1]));
  k("eintragen"); k("art","Korrektur"); tipp("1"); k("fragen"); k("ja"); await w(900);
  const t = txt(), satz = (t.match(/Der Zucker[^.]*Korrekturbereich\\./)||[""])[0];
  const drin = z >= b[0] && z <= b[1], unter = z < b[0];
  const luege = /bleibt/.test(satz) && !(/unter/.test(satz) ? unter : drin);
  pruefe(l + ": Zucker jetzt " + z + ", Bereich " + b.join(" bis "), "Satz passt zum Zucker von jetzt", satz || t.slice(0,200), satz ? !luege : !/bleibt laut Rechnung/.test(t));
}`);
