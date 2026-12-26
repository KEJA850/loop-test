// Startet die Vorlage im getrennten Chrome und klickt wie ein Mensch. Vorlage als erstes Argument.
import { readFileSync } from 'node:fs'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), wurzel = resolve(hier, '..', '..', '..'), bew = join(wurzel, 'tests', 'beweise');
const { fuehreAus } = await import(pathToFileURL(join(bew, 'chrome.mjs')).href);
export const datei = process.argv[2] || join(wurzel, 'vorlage.html');
export async function laufe(code) { const { wert, konsole } = await fuehreAus(readFileSync(join(bew, 'helfer.js'), 'utf8') + `\nconst kf=(t,w)=>{sperrBis=0;w=TAGW(t,w);const b=[...T.querySelectorAll('[data-tu="'+t+'"]')].find(e=>(w===undefined||e.dataset.w===String(w))&&!e.disabled&&!e.closest('[inert]'));if(!b)throw Error('Weg stimmt nicht mehr: '+t+' '+(w??'')+' | '+txt().slice(-300));b.click()};\nawait (async()=>{${code}})()`, datei); if (konsole.length) console.log('KONSOLE', konsole); return wert; }
