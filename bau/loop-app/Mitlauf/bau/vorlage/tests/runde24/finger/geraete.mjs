// Dasselbe wie a1 auf kleinen Geräten und mit großer Schrift, aufgeteilt auf a2 und a5. Dort rollt das ganze Blatt, und die Ziffern kleben unten
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { mitFinger } from './beruehrung.mjs';
const hier = dirname(fileURLToPath(import.meta.url));
export async function lauf(geraete) {
let rot = 0, gut = 0; const p = (was, soll, ist, ok) => { ok ? gut++ : rot++; console.log(`  ${ok ? 'ok    ' : 'FEHLER'} ${was}\n         erwartet:  ${soll}\n         geliefert: ${ist}`); };
console.log('Jede Ziffer zählt, auf jedem Gerät');
const GERAET = { '320 x 568': [320, 568, 20, 0], '375 x 667': [375, 667, 20, 0], '393 x 852': [393, 852, 54, 34] };
const PROBEN = [['Kohlenhydrate', 'k("eintragen")', 'S.kh', '45<5', '45'], ['Deine Dosis', 'k("eintragen");tipp("45");k("feld","dosis")', 'S.dosis', '4,55', '4,55'], ['Verteilt über', 'k("eintragen");tipp("45");k("feld","dosis");tipp("9");k("verz");k("feld","std")', 'S.std', '1,5', '1,5'],
  ['Korrekturbereich', 'k("tab","einstellungen");k("werteblatt");k("wert","Korrekturbereich")', 'S.zeilen[0][1]', '105', '105'], ['Fingertest', 'W.zucker={zustand:"kein_sensor"};zeichne();k("fingertest")', 'S.finger', '58', '58']];
const DAZWISCHEN = { nichts: '', 'neue Minute': 'JETZT++;zeichne()', 'Meldung kommt oder geht': 'S.meldung=S.meldung?"":"Gespeichert.";zeichne()' };
const konsole = await mitFinger(async ({ js, runter, hoch, mitte }) => {
  await js(readFileSync(join(hier, 'iphone.js'), 'utf8')); const kurz = () => js('await new Promise(r=>setTimeout(r,12))');
  await js('window.KLICK=(t,w)=>{sperrBis=0;[...T.querySelectorAll(\'[data-tu="\'+t+\'"]\')].filter(e=>!e.closest("[inert]")).find(e=>w===undefined||e.dataset.w===String(w)).click();sperrBis=0};window.TIPP=s=>{for(const c of s)KLICK("taste",c)};document.getElementById("klein").style.display="none"');
  for (const [g, [b, h, o, u]] of Object.entries(GERAET).filter(([g]) => geraete.includes(g))) for (const f of [17, 28, 53]) for (const sofort of [false, true]) { const falsch = []; await js(`TASTEN_SOFORT=${sofort}`);
    await js(`document.documentElement.style.fontSize="${f}px";T.style.cssText="width:${b}px;height:${h}px;border-radius:0;--oben:${o}px;--unten:${u}px"`);
    for (const [name, weg, lies, tippt, soll] of PROBEN) for (const [d, code] of Object.entries(DAZWISCHEN)) {
      await js(`erledigt=[];SPAET=false;DRUCK.length=LIEGT.length=VERLOREN.length=0;LAGE.value="normal";W=welt();S=start();zeichne();T.scrollIntoView();${weg.replaceAll('k(', 'KLICK(').replaceAll('tipp(', 'TIPP(')};sperrBis=0;SPAET=true`);
      for (const [i, c] of [...tippt].entries()) { await runter(await mitte('taste', c === '<' ? 'weg' : c)); if (i) await js('liefere()'); if (code) await js(code); await hoch(); await kurz(); }
      await js('while(liefere());SPAET=false'); const ist = await js(lies), weg0 = await js('VERLOREN.join(" ")'); if (ist !== soll || weg0) falsch.push(`${name}, ${d}: „${ist}“${weg0 ? ', verloren ' + weg0 : ''}`); }
    p(`${sofort ? 'Tasten hören selbst' : 'nur Klicks'}, ${g}, Schrift ${f}: ${PROBEN.length} Felder, ${Object.keys(DAZWISCHEN).join(', ')}`, 'jede Ziffer genau einmal', falsch.join(' | ') || 'jede Ziffer genau einmal', !falsch.length); }
});
for (const k of konsole) p('Konsole', 'nichts', k.slice(0, 300), false);
console.log(`${gut} bestanden, ${rot} Fehler`); process.exitCode = rot ? 1 : 0;
}
