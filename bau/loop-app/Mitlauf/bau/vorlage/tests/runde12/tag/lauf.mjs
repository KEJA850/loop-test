// Hilfen für meine Beweise. node <beweis>.mjs [vorlage.html]
import { readFileSync } from 'node:fs'; import { join, resolve } from 'node:path'; import { pathToFileURL } from 'node:url';
import { fileURLToPath } from 'node:url';
const B = resolve(fileURLToPath(new URL('../../beweise', import.meta.url)));
export const { fuehreAus } = await import(pathToFileURL(join(B,'chrome.mjs')).href);
export const datei = resolve(process.argv[2] || join(B, '../../vorlage.html'));
export const hilfe = readFileSync(join(B,'helfer.js'),'utf8') + `
const blattText=()=>(T.querySelector('.blatt')||T).innerText.replace(/\\s+/g,' ');
const frageText=()=>(T.querySelector('.frage')?.innerText||'').replace(/\\s+/g,' ');
const vor=m=>{k('zeit','eintrag');zeit(m);k('zeitok')};
const zeit=m=>{const ziel=m;for(let i=0;i<400&&S.vor!==ziel;i++){const d=ziel-S.vor;const st=Math.abs(d)>=60?(d>0?'+60':'-60'):Math.abs(d)>=5?(d>0?'+5':'-5'):null;if(!st)throw Error('Zeit '+m+' geht nicht in 5er-Schritten');const a=S.vor;k('vor',st);if(S.vor===a)throw Error('Zeit '+m+' nicht erreichbar, steht bei '+S.vor)}};
const eintraege=()=>W.eintraege.map(e=>zeitVon(abs(e))+' '+name(e)+(e.du?' '+z(e.du)+' IE':'')).join(' | ');
const mahl=(g,d,m=0,o={})=>{k('eintragen');tipp(String(g));k('feld','dosis');tipp(d);if(o.verz){k('verz');tipp(o.verz[0]);k('feld','std');tipp(o.verz[1])}if(m)vor(m);k('fragen');const f=frageText();if(o.nurFrage)return f;k('ja',o.pen?'pen':undefined);return f};
const korr=(d,m=0,o={})=>{k('eintragen');k('art','Korrektur');tipp(d);if(o.verz){k('verz');tipp(o.verz[0]);k('feld','std');tipp(o.verz[1])}if(m)vor(m);k('fragen');const f=frageText();if(o.nurFrage)return f;k('ja',o.pen?'pen':undefined);return f};
const pumpe=(art,m=0,rate,dauer,proz)=>{k('eintragen');k('art','Pumpe');k('pumpe',art);if(rate!=null){if(proz)k('prozent');k('feld','rate');tipp(rate);k('feld','dauer');tipp(dauer)}if(m)vor(m);k('fragen');const f=frageText();k('ja');return f};
const wieder=m=>{k('laeuft');zeit(m);k('zeitok');const f=frageText();k('ja');return f};
const fertig=()=>{if(q('fertig'))k('fertig')};
const lesen=m=>{const e=W.eintraege.find(m);k('tab','verlauf');k('oeffne',e.id);return blattText()};
`;
export async function beweis(titel, code) {
  const { wert, konsole } = await fuehreAus(hilfe + `\nawait (async()=>{${code}})();erg`, datei);
  let schlecht = konsole.length; console.log(titel); konsole.forEach(k => console.log('  KONSOLE', k));
  for (const e of wert) { if (!e.gut) schlecht++; console.log(`  ${e.gut ? 'ok    ' : 'FEHLER'} ${e.was}\n         erwartet:  ${e.erwartet}\n         geliefert: ${e.geliefert}`); }
  process.exitCode = schlecht ? 1 : 0;
}
