// „Mehr 95 %“ über die maximale Basalrate hinaus: Bei IE/h warnt die Vorlage, bei Prozent nicht. node beweis2_vorlage.mjs <vorlage.html>, Ausgang 1 = Fehler da
import { pathToFileURL } from 'node:url'; import { resolve, dirname, join } from 'node:path';
const vorlage = resolve(process.argv[2]), { beweis } = await import(pathToFileURL(join(process.argv[3] ? resolve(process.argv[3]) : join(dirname(vorlage), 'tests'), 'runde8/tag/lauf.mjs')));
await beweis('Mehr Basal über der maximalen Basalrate (hier 1,50, normal jetzt 0,95)', `
lage("normal");W.werte["Maximale Basalrate"]=[[0,"1,50"]];
const mehr=(pz,r)=>{k("eintragen");k("art","Pumpe");k("pumpe","Mehr");if(pz)k("prozent");k("feld","rate");tipp(r);k("feld","dauer");tipp("4");const t=T.querySelector(".blatt .warn")?.innerText||"nichts";k("abbrechen");k("ja");return t};
const a=mehr(false,"1,85"),b=mehr(true,"95");pruefe("Gegenprobe: 1,85 IE/h","Warnung",a,/maximale Basalrate/.test(a));pruefe("Mehr 95 %, das wären 1,85 IE/h, die Pumpe hält bei 1,50 fest","Warnung oder Hinweis „höchstens 1,50“",b,/maximale|höchstens/i.test(b));`);
