// Dosis eingetragen, während die Pause noch als laufend notiert ist: Die App sagt „tipp danach auf Läuft wieder“. Genau diese Reihenfolge kostet den Vergleich.
import { fuehreAus, pcOrdner } from '../../beweise/chrome.mjs'; import { HILFE } from '../../runde7/ablauf/lauf.mjs';
import { writeFileSync, mkdtempSync, rmSync } from 'node:fs'; import { spawnSync } from 'node:child_process'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath } from 'node:url'; import { tmpdir } from 'node:os';
const hier = dirname(fileURLToPath(import.meta.url)), o = mkdtempSync(join(tmpdir(), 'tag-'));
const weg = zuerst => `
const spaet=(t,n)=>{const d=new Date(t);return new Date(d.getTime()+n*60000+3600000).toISOString().slice(0,16)+":00+01:00"};
W.eintraege=W.eintraege.filter(e=>e.id<11);lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");while(S.vor<180)k("vor","+60");k("zeitok");k("fragen");k("ja");
W.eintraege[0].eingabe=JETZT-180;                      // die Pause hat sie gleich notiert, die Uhr der Vorlage steht
const wieder=()=>{k("laeuft");while(S.vor<60)k("vor","+60");k("zeitok");k("ja")};
let rf="";const dosis1=()=>{k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");rf=S.frage.text.replace(/<br>/g," / ").replace(/<[^>]*>/g,"");k("ja");k("fertig")};
${zuerst ? 'wieder();dosis1();' : 'dosis1();wieder();'}
const d=datenDatei(),p=d.pumpe.at(-1),e=d.eintraege.find(x=>+x.id>10);
${zuerst ? 'e.eingabe=spaet(e.eingabe,1);e.loop.berechnet=spaet(e.loop.berechnet,1);' : 'p.ende_eingabe=spaet(p.ende_eingabe,1);'}      // zwei Tipps in derselben Minute gibt es am echten iPhone nicht
d.erstellt=spaet(d.erstellt,3);({frage:rf,ende:p.ende,ende_eingabe:p.ende_eingabe,berechnet:e.loop.berechnet,d})`;
const erg = [];
for (const zuerst of [false, true]) {
  const { wert } = await fuehreAus(HILFE + weg(zuerst), process.argv[2]); const f = join(o, 'a.json'); writeFileSync(f, JSON.stringify(wert.d));
  const p = spawnSync('python', ['-B', '-X', 'utf8', join(hier, 'pc.py'), pcOrdner, f], { encoding: 'utf8' }); if (p.status) { console.log(p.stderr); process.exit(2); }
  const x = JSON.parse(p.stdout)[0]; erg.push([wert, x]);
  console.log(`${zuerst ? 'Zuerst „Läuft wieder“, dann die Dosis' : 'So wie die App es sagt: zuerst die Dosis, danach „Läuft wieder“'}\n  Rückfrage: ${wert.frage}\n  Pause bis ${wert.ende.slice(11, 16)}, eingetragen ${wert.ende_eingabe.slice(11, 16)}, Loop gerechnet ${wert.berechnet.slice(11, 16)}\n  PC: zählt=${x.zaehlt}, ${x.hinweis || 'kein Hinweis'}, PC-Zahl ${x.pc}\n`);
}
rmSync(o, { recursive: true, force: true });
const schlecht = /danach auf „Läuft wieder“/.test(erg[0][0].frage) && !erg[0][1].zaehlt && erg[1][1].zaehlt; console.log(schlecht ? 'FEHLER: Der Rat der App führt zum verlorenen Vergleich, umgekehrt zählt er.' : 'ok'); process.exitCode = schlecht ? 1 : 0;
