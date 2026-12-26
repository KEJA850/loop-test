// Aufruf jedes Beweises: node <beweis>.mjs [vorlage.html]. Ausgang 1 = Fehler da, 0 = weg
import { readFileSync } from 'node:fs'; import { join, resolve, dirname } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), B = resolve(hier, '../../beweise');
const { fuehreAus, standard } = await import(pathToFileURL(join(B, 'chrome.mjs')).href);
const HILFE = `const fr=()=>S.frage?S.frage.titel+" | "+S.frage.text.replace(/<!--.*?-->/g,"").replace(/<br>/g," / ").replace(/<[^>]*>/g,""):"(kein Fenster)";
const umst=(art,proz,h,vor)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",art);if(art!=="Pausiert"){S.prozent=true;S.rate=String(proz);S.dauer=String(h)}S.vor=vor;zeichne();k("fragen");k("ja")};
const notiz=(art,vor)=>{S=start();zeichne();k("notiz");k("notizart",art);S.vor=vor;zeichne();k("notizok")};`;
export const seite = async js => { const { wert, konsole } = await fuehreAus(readFileSync(join(B, 'helfer.js'), 'utf8') + HILFE + `\nlet R={};await (async()=>{${js}})();R`, process.argv[2] || standard); if (konsole.length) console.log('KONSOLE', konsole); return wert; };
export const ende = l => { let n = 0; for (const [was, erwartet, geliefert, gut] of l) { if (!gut) n++; console.log(`${gut ? 'ok    ' : 'FEHLER'} ${was}\n       erwartet:  ${erwartet}\n       geliefert: ${geliefert}`); } process.exitCode = n ? 1 : 0; };
