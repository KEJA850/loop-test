// Vorlage mit der Uhrzeit 23:55, sonst unverändert: Die Umstellung von gestern, 16:00 ist dann 32 Stunden her
import { readFileSync, writeFileSync, rmSync } from 'node:fs'; import { join, resolve, dirname } from 'node:path'; import { fileURLToPath } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), alt = readFileSync(resolve(process.argv[2] || join(hier, '../../../vorlage.html')), 'utf8'), neu = alt.replace('let JETZT = 12 * 60 + 41', 'let JETZT = 23 * 60 + 55'); if (neu === alt) throw Error('Uhrzeit nicht gefunden');
const d = join(hier, `b9-${process.pid}.html`); writeFileSync(d, neu); process.argv[2] = d; const { beweis } = await import('./lauf.mjs');
await beweis('Umstellung älter als 24 Stunden: „Vertippt? Lösch den Eintrag und trag ihn neu ein“, aber neu eintragen geht nicht mehr', `
lage("normal");k("tab","verlauf");k("oeffne",7);const b=blattText();k("abbrechen");k("tab","heute");
k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,5");k("feld","dauer");tipp("1,5");k("zeit","eintrag");for(let i=0;i<40;i++)k("vor","+60");const frueh=zeitVon(JETZT-S.vor);
pruefe("Eintrag von gestern, 16:00. Frühester Beginn beim neuen Eintragen: "+frueh,"kein Rat zum Löschen und Neu-Eintragen, wenn es nicht mehr geht",(b.match(/Vertippt.*$/)||["kein Rat"])[0],!/Vertippt/.test(b)||JETZT-S.vor<=-480);`);
rmSync(d);
