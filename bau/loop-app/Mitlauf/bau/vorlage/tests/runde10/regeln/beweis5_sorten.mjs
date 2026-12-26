// „Loop rechnet ab dem Wechsel anders.“ Bei NovoRapid, Humalog und Apidra nimmt Loop 3.14.15 dieselbe Kurve (InsulinModelProvider.swift:19-29, default), ebenso bei Fiasp und Lyumjev (ExponentialInsulinModelPreset.swift: beide 360, 55, 10 Minuten).
// node beweis5_sorten.mjs <vorlage.html>   Ausgang 1 = Fehler da, 0 = weg
import { pathToFileURL } from 'node:url'; import { resolve, dirname, join } from 'node:path';
const vorlage = resolve(process.argv[2]), { fuehreAus } = await import(pathToFileURL(resolve(dirname(vorlage), 'tests/beweise/chrome.mjs')));
const { wert } = await fuehreAus(`const gruppe={NovoRapid:1,Humalog:1,Apidra:1,Fiasp:2,Lyumjev:2},aus=[];
for(const [a,b] of [["NovoRapid","Humalog"],["NovoRapid","Apidra"],["Fiasp","Lyumjev"],["NovoRapid","Fiasp"]]){LAGE.value="normal";LAGE.dispatchEvent(new Event("change"));W.insulin=a;S=start({ansicht:"einstellungen",blatt:"insulinblatt"});zeichne();
const k=(t,w)=>{sperrBis=0;[...T.querySelectorAll('[data-tu="'+t+'"]')].find(e=>w===undefined||e.dataset.w===w).click()};k("insulin",b);k("zeitok");const t=T.querySelector(".frage").innerText.replace(/\\s+/g," ");aus.push([a+" auf "+b,gruppe[a]!==gruppe[b],/rechnet ab dem Wechsel anders/.test(t),t])}aus`, vorlage);
let schlecht = 0; for (const [n, anders, sagt, t] of wert) { const gut = anders === sagt; if (!gut) schlecht++; console.log(`${gut ? 'ok    ' : 'FEHLER'} ${n}: Loop rechnet ${anders ? 'anders' : 'gleich'}, die App sagt ${sagt ? '„rechnet ab dem Wechsel anders“' : 'nichts davon'}\n       ${t}`); }
process.exitCode = schlecht ? 1 : 0;
