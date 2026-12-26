// Starter für eigene Beweise. Nimmt immer den freien (nicht gesperrten) Knopf, sonst wie helfer.js
import { readFileSync } from 'node:fs'; import { join } from 'node:path'; import { fuehreAus, hier, standard } from '../../beweise/chrome.mjs';
export const HILFE = readFileSync(join(hier, 'helfer.js'), 'utf8').replace(/^const q=.*$/m, `const q=(t,w)=>{w=TAGW(t,w);const a=[...T.querySelectorAll('[data-tu="'+t+'"]')].filter(e=>w===undefined||e.dataset.w===String(w));return a.find(e=>!e.closest("[inert]"))||a[0]};`) + `
const datei=()=>{const d=datenDatei();delete d.erstellt;return JSON.stringify(d)};
const blattText=()=>T.querySelector(".blatt")?.innerText.replace(/\\s+/g," ")||"";
const senden=async ziel=>{k("vorbereiten");await w(1250);k("gesendet",ziel||"AirDrop")};
`;
export async function erkunde(code) { const { wert, konsole } = await fuehreAus(HILFE + `\nconst aus=[];const sag=(n,v)=>aus.push(n+": "+(typeof v==="string"?v:JSON.stringify(v)));await (async()=>{${code}})();aus`, process.argv[2] || standard); wert.forEach(x => console.log(x + '\n')); if (konsole.length) console.log('KONSOLE', konsole); }
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(HILFE + `\nawait (async()=>{${code}})();erg`, process.argv[2] || standard);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(x => console.log('  KONSOLE', x));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
