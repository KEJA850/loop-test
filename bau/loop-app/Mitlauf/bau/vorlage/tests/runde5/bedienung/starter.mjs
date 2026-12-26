// Starter für die Beweise dieser Runde. Ausgang 1 = Fehler da, 0 = weg. Aufruf: node pX-....mjs [andere vorlage.html]
import { sitzung, VORLAGE } from './sitzung.mjs'; import { resolve } from 'node:path';
export const HILFE = `globalThis.q1=(t,w)=>[...T.querySelectorAll('[data-tu="'+t+'"]')].find(e=>w===undefined||e.dataset.w===String(w));
globalThis.kl=(t,w)=>{sperrBis=0;const b=q1(t,w);if(!b||b.disabled||b.closest('[inert]'))throw Error((b?'gesperrt ':'fehlt ')+t+' '+(w??'')+' bei '+schluessel());b.click()};globalThis.ti=s=>[...s].forEach(c=>kl('taste',c));
globalThis.nu=(l='normal',m={})=>{W=welt({lage:l,...m});lageAnwenden();S=start();sperrBis=0;zeichne()};globalThis.kleid=(d,m='hell',b=null)=>{A={design:d,modus:m,bild:b,aussen:true};anziehen()};
globalThis.gr=(b,h)=>{T.style.width=b+'px';T.style.height=h+'px'};globalThis.sicht=(e,r)=>{const a=e.getBoundingClientRect(),b=r.getBoundingClientRect();return Math.round(Math.max(0,Math.min(a.bottom,b.bottom)-Math.max(a.top,b.top)))};
globalThis.eing=(n,v)=>{const e=T.querySelector('[data-eingabe="'+n+'"]');e.value=v;e.dispatchEvent(new Event('input',{bubbles:true}))};
globalThis.sty=document.createElement('style');sty.textContent='*{transition:none!important} #telefon{position:fixed!important;left:0!important;top:0!important;z-index:99;box-shadow:none!important} section.reihe{display:none}';document.head.append(sty);1`;
export async function beweis(titel, fn) {
  let l; try { l = await sitzung(async c => { await c.js(HILFE); return await fn(c); }, { datei: process.argv[2] ? resolve(process.argv[2]) : VORLAGE }); } catch (e) { console.log('ABBRUCH', e.message.slice(0, 400)); process.exitCode = 2; return; }
  console.log(titel); for (const x of l) console.log(`  ${x.gut ? 'ok    ' : 'FEHLER'} ${x.was}\n         erwartet:  ${x.erwartet}\n         geliefert: ${x.geliefert}`); process.exitCode = l.some(x => !x.gut) ? 1 : 0;
}
