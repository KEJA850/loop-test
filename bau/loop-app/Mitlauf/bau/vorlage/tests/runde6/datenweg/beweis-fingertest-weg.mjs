// Fingertest eintragen, Dosis damit vergleichen, Fingertest löschen: Er ist ganz aus der Datei weg, obwohl nichts überschrieben werden darf.
// node beweis-fingertest-weg.mjs [vorlage.html]     Ausgang 1 = Fehler da
import { laufe } from './hilfe.mjs';
const r = await laufe(`lage('alt'); k('fingertest'); tipp('139'); k('fingerok'); const vorher = datenDatei().zucker.filter(z => z[2] === 'f');
 dosis('45','4,0'); k('fragen'); k('ja'); k('fertig'); const loop = datenDatei().eintraege.at(-1).loop, id = W.eintraege.find(e => e.typ === 'Zucker').id;
 k('tab','verlauf'); k('oeffne', id); k('loeschen'); k('ja'); const d = datenDatei(), e = d.eintraege.at(-1); delete d.eintraege;
 return { vorher, verweis: loop.fingertest, grund: e.ohne_vergleich, wertDa: /[:,]139[,}\\]]/.test(JSON.stringify([d, e.frueher.at(-1).stand.loop])), nummerDa: JSON.stringify(d.zucker).includes('"' + loop.fingertest + '"') };`);
console.log('  vor dem Löschen:', JSON.stringify(r.vorher), ', die Dosis verweist auf Fingertest', JSON.stringify(r.verweis), ', danach ohne_vergleich =', r.grund);
console.log(r.wertDa ? 'WEG: Der gelöschte Fingertest steht noch in der Datei.' : 'FEHLER DA: Der gelöschte Fingertest fehlt in der Datei ganz, auch die Nummer, auf die der Eintrag verweist.'); process.exitCode = r.wertDa ? 0 : 1;
