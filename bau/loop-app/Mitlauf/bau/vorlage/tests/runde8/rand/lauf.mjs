// Starter: node <beweis>.mjs [vorlage.html]. Ausgang 1 = Fehler da, 0 = weg, 2 = Weg stimmt nicht mehr
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), B = resolve(hier, '..', '..', 'beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
const helfer = readFileSync(join(B, 'helfer.js'), 'utf8') + '\nconst blattText=()=>(T.querySelector(".frage")||T.querySelector(".blatt")||T).innerText.replace(/\\s+/g," ");const eing=(n,v)=>{const e=T.querySelector(\'[data-eingabe="\'+n+\'"]\');e.value=v;e.dispatchEvent(new Event("input",{bubbles:true}))};';
export async function lauf(code, datei = process.argv[2] || standard) { return fuehreAus(helfer + `\nconst aus=[];const sag=(...x)=>aus.push(x.map(y=>typeof y==="string"?y:JSON.stringify(y)).join(" "));await (async()=>{${code}})();({aus,erg})`, datei); }
export async function beweis(titel, code) {
  let r; try { r = await lauf(code); } catch (e) { console.log(titel + '\n  ABBRUCH ' + String(e.message).slice(0, 600)); process.exitCode = 2; return; }
  let schlecht = r.konsole.length; console.log(titel); r.konsole.forEach(k => console.log('  KONSOLE', k)); r.wert.aus.forEach(a => console.log('   ' + a));
  for (const e of r.wert.erg) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
