// Jeder Tipp zählt genau einmal, auch wenn der Finger schon wieder liegt, bevor der Klick davor verarbeitet ist (Simulator 26.12.2026: aus 55 g wurden 5 g)
// Mit echten Berührungen und der Regel des iPhones (iphone.js)
import { readFileSync } from 'node:fs'; import { fileURLToPath } from 'node:url'; import { join, dirname } from 'node:path'; import { mitFinger } from './beruehrung.mjs';
const hier = dirname(fileURLToPath(import.meta.url)); let rot = 0, gut = 0; const p = (was, soll, ist, ok) => { ok ? gut++ : rot++; console.log(`  ${ok ? 'ok    ' : 'FEHLER'} ${was}\n         erwartet:  ${soll}\n         geliefert: ${ist}`); };
console.log('Jede Ziffer zählt');
// Name, Weg dorthin, was dann dasteht
const FELDER = [
  ['Kohlenhydrate', 'k("eintragen")', 'S.kh', [['55', '55'], ['120', '120'], ['45<', '4']]],
  ['Deine Dosis', 'k("eintragen");k("art","Korrektur")', 'S.dosis', [['12', '12'], ['4,5', '4,5'], ['0,55', '0,55'], ['55<', '5']]],
  ['Davon später', 'k("eintragen");tipp("45");k("feld","dosis");tipp("9");k("verz")', 'S.spaeter', [['5,5', '5,5']]],
  ['Verteilt über', 'k("eintragen");tipp("45");k("feld","dosis");tipp("9");k("verz");k("feld","std")', 'S.std', [['1,5', '1,5']]],
  ['Neue Basalrate', 'k("eintragen");k("art","Pumpe");k("pumpe","Weniger");k("prozent")', 'S.rate', [['0,55', '0,55']]],
  ['Fingertest', 'W.zucker={zustand:"kein_sensor"};zeichne();k("fingertest")', 'S.finger', [['115', '115'], ['99', '99']]],
  ['Vorzeitig abgebrochen', 'k("tab","verlauf");k("oeffne",5);k("abbruch")', 'S.menge', [['1,1', '1,1']]],
  ['Lieblingsessen', 'k("eintragen");k("essen");k("favneu");k("feld","favg")', 'S.favg', [['55', '55']]],
  ['Wert aus dem Arztplan', 'k("tab","einstellungen");k("werteblatt");k("wert","Maximaler Bolus")', 'S.zeilen[0][1]', [['11', '11'], ['7,55', '7,55']]]
];
// Was zwischen Aufsetzen und Loslassen dazwischenkommt
const DAZWISCHEN = { nichts: '', 'neue Minute': 'JETZT++;zeichneBald();zeichne()', 'neuer Zucker': 'ZWERT=(globalThis.ZWERT||100)+7;W.zucker={zustand:"wert",wert:ZWERT,pfeil:"→",wort:"stabil",zeit:JETZT};zeichne()', 'eine Meldung': 'sagen("Gespeichert.");zeichne()', 'Meldung läuft ab': 'S.meldung=S.meldung?"":"Gespeichert.";zeichne()' };
const konsole = await mitFinger(async ({ js, runter, hoch, mitte }) => {
  await js(readFileSync(join(hier, 'iphone.js'), 'utf8')); const kurz = () => js('await new Promise(r=>setTimeout(r,12))');
  const auf = async weg => { await js(`erledigt=[];SPAET=false;DRUCK.length=LIEGT.length=VERLOREN.length=0;LAGE.value="normal";W=welt();S=start();zeichne();T.scrollIntoView();${weg.replaceAll('k(', 'KLICK(').replaceAll('tipp(', 'TIPP(')};sperrBis=0`); };
  await js('window.KLICK=(t,w)=>{sperrBis=0;[...T.querySelectorAll(\'[data-tu="\'+t+\'"]\')].filter(e=>!e.closest("[inert]")).find(e=>w===undefined||e.dataset.w===String(w)).click();sperrBis=0};window.TIPP=s=>{for(const c of s)KLICK("taste",c)}');
  // Eine Folge von Knöpfen schnell hintereinander: Der Klick davor kommt immer erst, wenn der nächste Finger schon liegt
  const folge = async (knoepfe, dazwischen) => { await js('SPAET=true');
    for (const [i, [tu, w]] of knoepfe.entries()) { const m = await mitte(tu, w); if (!m) return 'Knopf fehlt: ' + tu + ' ' + w; await runter(m); if (i) await js('liefere()'); if (dazwischen) await js(dazwischen); await hoch(); await kurz(); }
    await js('while(liefere());SPAET=false'); return ''; };
  for (const sofort of [false, true]) { await js(`TASTEN_SOFORT=${sofort}`); const art = sofort ? 'Tasten hören selbst' : 'nur Klicks';
  for (const [name, weg, lies, proben] of FELDER) for (const [tippt, soll] of proben) { const falsch = [];
    for (const [d, code] of Object.entries(DAZWISCHEN)) { await auf(weg); const f = await folge([...tippt].map(c => ['taste', c === '<' ? 'weg' : c]), code), ist = await js(lies), weg0 = await js('VERLOREN.join(" ")'); if (f || ist !== soll || weg0) falsch.push(`${d}: „${ist}“${weg0 ? ', verloren ' + weg0 : ''}${f}`); }
    p(`${art}, ${name}: schnell „${tippt.replace('<', '⌫')}“, dazwischen ${Object.keys(DAZWISCHEN).join(', ')}`, `immer „${soll}“`, falsch.join(' | ') || `immer „${soll}“`, !falsch.length); }
  // Alle anderen Knöpfe, die man schnell hintereinander tippt
  const ANDERE = [
    ['Uhrzeit dreimal „−5“', 'k("eintragen");k("zeit","eintrag")', [['vor', '+5'], ['vor', '+5'], ['vor', '+5']], 'S.vor', 15],
    ['Uhrzeit „−60“, „−5“, „+5“', 'k("eintragen");k("zeit","eintrag")', [['vor', '+60'], ['vor', '+5'], ['vor', '-5']], 'S.vor', 60],
    ['Art hin und her', 'k("eintragen")', [['art', 'Korrektur'], ['art', 'Nur Essen'], ['art', 'Korrektur']], 'S.art', 'Korrektur'],
    ['Feld gewechselt und gleich getippt', 'k("eintragen");tipp("45")', [['feld', 'dosis'], ['taste', '1'], ['taste', '2']], 'S.kh+" "+S.dosis', '45 12'],
    ['Zurück ins Feld ohne Komma', 'k("eintragen");k("feld","dosis");tipp("4")', [['feld', 'kh'], ['taste', '5'], ['taste', '5']], 'S.kh+" "+S.dosis', '55 4'],
    ['Art gewechselt und gleich getippt', 'k("eintragen")', [['art', 'Korrektur'], ['taste', '2'], ['taste', '2']], 'S.dosis', '22'],
    // Danach rutschen neue Felder herein, der Schalter liegt woanders. Nur mit Klicks fällt der zweite Tipp aus, darf aber nichts anderes treffen. Hören die Tasten selbst, gilt er dem Schalter, auf dem er aufgesetzt hat: aus und wieder an
    ['Schalter „Teil verzögert“ zweimal, er verschiebt sich', 'k("eintragen");tipp("45");k("feld","dosis");tipp("9")', [['verz'], ['verz']], 'String(!!S.verz)+" "+S.kh+" "+S.dosis+" "+S.art', sofort ? 'false 45 9 Mahlzeit' : 'true 45 9 Mahlzeit', true]];
  for (const [name, weg, knoepfe, lies, soll, darfFehlen] of ANDERE) { const falsch = []; for (const [d, code] of Object.entries(DAZWISCHEN)) { await auf(weg); const f = await folge(knoepfe, code), ist = await js(lies), weg0 = darfFehlen ? '' : await js('VERLOREN.join(" ")'); if (f || ist !== soll || weg0) falsch.push(`${d}: ${ist}${weg0 ? ', verloren ' + weg0 : ''}${f}`); }
    p(art + ', ' + name, `immer ${soll}`, falsch.join(' | ') || `immer ${soll}`, !falsch.length); }
  }
  // Eine Meldung, die auf den Finger gewartet hat, kommt danach auch wirklich. Er liegt auf der Überschrift, also zeichnet danach kein Tipp
  await auf('k("eintragen")'); const h3 = await js('(()=>{const r=T.querySelector(".blattkopf h3").getBoundingClientRect();return {x:r.left+r.width/2,y:r.top+r.height/2}})()'), da = () => js('!!T.querySelector(".blatt .meldezeile")');
  await runter(h3); await js('sagen("Gespeichert.");zeichne()'); const dabei = await da(); await hoch(); await js('await new Promise(r=>setTimeout(r,700))'); const danach = await da(); p('Meldung, während ein Finger liegt', 'erst danach', `dabei ${dabei}, danach ${danach}`, !dabei && danach);
  // Gegenprobe: gewöhnlich getippt, jeder Klick kommt sofort. Nichts zählt doppelt
  await auf('k("eintragen")'); for (const c of '1234'.slice(0, 3)) { const m = await mitte('taste', c); await runter(m); await hoch(); await kurz(); } p('gewöhnlich „123“', '123', await js('S.kh'), await js('S.kh') === '123');
});
for (const k of konsole) p('Konsole', 'nichts', k.slice(0, 300), false);
console.log(`${gut} bestanden, ${rot} Fehler`); process.exitCode = rot ? 1 : 0;
