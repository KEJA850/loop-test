// tag: Eintrag ändern, „Nur Essen“ angetippt und wieder zurück, dann „Korrektur“: Die Uhrzeit der Dosis springt still.
import { pathToFileURL, fileURLToPath } from 'node:url'; import { join, dirname, resolve } from 'node:path'; import { readFileSync } from 'node:fs';
const B = resolve(dirname(fileURLToPath(import.meta.url)), '../../beweise');
const { fuehreAus } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + `
await (async()=>{
 const los=async wege=>{
  lage("normal");
  // Mahlzeit 45 g, 4 IE, abgegeben 11:41, gegessen 30 Minuten davor, nur über Knöpfe
  k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("zeit","eintrag");k("vor","60");k("zeitok");k("essen");for(let i=0;i<6;i++)k("essvor","-5");k("essenok");k("fragen");k("ja");k("fertig");
  const e=[...W.eintraege].sort((a,b)=>b.id-a.id)[0],id=e.id,vorher=uhr(abs(e));
  k("tab","verlauf");k("oeffne",id);k("aendern");for(const a of wege)k("art",a);
  k("fragen");const frage=S.frage.text.replace(/<br>/g," / ").replace(/<[^>]*>/g,"");k("ja");
  const n=eintrag(id);return {vorher,nachher:uhr(abs(n)),frage,datei:datenDatei().eintraege.find(x=>x.id===String(id)).zeit};
 };
 for(const w of [["Korrektur"],["Nur Essen","Mahlzeit","Korrektur"],["Nur Essen","Korrektur","Mahlzeit"]]){const r=await los(w);pruefe("Mahlzeit > "+w.join(" > ")+", die Uhrzeit nie angefasst","Dosis bleibt bei "+r.vorher,"Dosis um "+r.nachher+", Datei "+r.datei+", Frage: "+r.frage,r.nachher===r.vorher)}
})();erg`, resolve(process.argv[2] || join(B, '../../vorlage.html')));
let schlecht = konsole.length; konsole.forEach(k => console.log('KONSOLE', k));
for (const e of wert) { if (!e.gut) schlecht++; console.log(`${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n   erwartet:  ${e.erwartet}\n   geliefert: ${e.geliefert}`); }
process.exitCode = schlecht ? 1 : 0;
