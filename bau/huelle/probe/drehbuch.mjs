// Spielt jedes Drehbuch aus d2/UITests in Chrome. So fällt ein falscher Knopf oder Satz auf, bevor ein Mac startet
// Die Schrift-Tests laufen dabei so groß wie auf einem iPhone SE, in Schrift 17 und 53. SCHRIFTART=Verdana davor nimmt eine breitere, dann muss die Messung Mängel finden
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gruppe, hier, warte } from './huelle.mjs';

const tests = name => readFileSync(join(hier, '..', 'd2', 'UITests', name), 'utf8');
const swift = tests('D2Tests.swift');
const literal = t => JSON.parse(`"${t}"`);
const eingabe = literal(swift.match(/static let eingabe = "(.*)"/)[1]);
const buchung = eingabe + literal(swift.match(/static let buchung = eingabe \+ "(.*)"/)[1]);
const rechne = t => [...t.matchAll(/Self\.(eingabe|buchung)|"((?:[^"\\]|\\\(\w+\))*)"/g)].map(m => m[1] === 'eingabe' ? eingabe : m[1] === 'buchung' ? buchung : m[2]).join('');
const faelle = {};
let test = '';
for (const zeile of (swift + tests('SchriftTests.swift')).split('\n')) {
  test = zeile.match(/func (\w+)\(/)?.[1] ?? test;
  const m = zeile.match(/starte\((?:neu: "(\w+)"(?:, )?)?(?:drehbuch: ((?:Self\.\w+|"[^"]*")(?: \+ "[^"]*")*))/);
  const b = zeile.match(/messe\("([\w-]+)", (?:neu: "(\w+)", )?drehbuch: "([^"]*)"\)/);
  if (b) for (const schrift of [17, 53]) faelle[`${test} ${b[1]}, Schrift ${schrift}`] = spieleBild(b[2], b[3], schrift);
  if (!m?.[2]) continue;
  // Nach „neu“ ist gebucht, wenn das Drehbuch das verlangt, sonst steht noch die Frage da
  const schonGebucht = !m[1] && m[2].includes('ohne:schon');
  const text = rechne(m[2]);
  const inhalt = m[1] ?? '4';
  for (const ansicht of text.includes('\\(ansicht)') ? ['heute', 'verlauf', 'daten', 'einstellungen'] : ['']) {
    const buch = text.replace('\\(ansicht)', ansicht).replace('\\(titel)', ansicht.charAt(0).toUpperCase() + ansicht.slice(1)).replace('\\(feld)', 'dosis');
    faelle[`${test}${ansicht && ' ' + ansicht}: ${buch.length > 70 ? '…' + buch.slice(-70) : buch}`] = async ({ oeffne }) => {
      const a = await oeffne({ inhalt });
      // Ohne „neu“ läuft es nach einer beendeten Buchung weiter. Hier zuerst eine Dosis mit offener Frage
      if (!m[1]) { for (const s of buchung.split(';')) await schritt(a, s); if (schonGebucht) { await a.k('ja'); await a.sieht('Gespeichert'); } await warte(600); await a.neustart(); await a.steht(20); }
      for (const s of buch.split(';')) await schritt(a, s);
    };
  }
}
// Wie auf einem iPhone SE. Was nicht passt, macht den Fall rot
function spieleBild(neu, buch, schrift) {
  const [, davor] = neu ? [] : tests('SchriftTests.swift').match(/messe\("einrichtung-3", neu: "leer", drehbuch: "([^"]*)"/);
  return async ({ oeffne, p }) => {
    const a = await oeffne({ inhalt: neu ?? 'leer', flaeche: [375, 667], schrift, schriftart: process.env.SCHRIFTART });
    if (davor) { for (const s of davor.split(';')) if (!s.startsWith('messen:')) await schritt(a, s); await warte(600); await a.neustart(); await a.steht(20); }
    a.messungen = [];
    for (const s of (buch + ';marke:1').split(';')) await schritt(a, s);
    p('so oft gemessen wie verlangt', a.messungen.length === buch.split('messen:').length - 1, a.messungen.length);
    for (const m of a.messungen) {
      p(`${m.name}: Schrift ${schrift}`, m.schrift === schrift, m.schrift);
      p(`${m.name}: auf dem Gerät und auf 320 x 568 gemessen`, m.messungen.map(f => f.breite + 'x' + f.hoehe).join() === '375x667,320x568', m.messungen);
      for (const f of m.messungen) p(`${m.name}, ${f.breite} x ${f.hoehe}, Schrift ${schrift}`, !f.anzahl, f.maengel);
    }
  };
}
// Der linke Rand des Fotos, gelesen wie in d2/UITests/Marke.swift
async function liesMarke(a) {
  const h = await a.seite.js('innerHeight'), r = await a.seite.send('Page.captureScreenshot', { format: 'png', clip: { x: 0, y: 0, width: 4, height: h, scale: 1 } });
  const punkte = await a.seite.js(`await (async () => { const b = new Image(); b.src = "data:image/png;base64,${r.result.data}"; await b.decode(); const c = document.createElement("canvas"); c.width = 4; c.height = ${h}; const f = c.getContext("2d"); f.drawImage(b, 0, 0); return [...f.getImageData(1, 0, 1, ${h}).data]; })()`);
  const art = Array.from({ length: h }, (_, i) => { const [r, g, b] = punkte.slice(i * 4, i * 4 + 3); return r > g + 80 && b > g + 80 ? '1' : g > r + 80 && g > b + 80 ? '0' : b > r + 80 && b > g + 80 ? 'b' : ' '; }).join('');
  const m = art.match(/b{4}((?:0000|1111){4})b{4}/);
  return m ? parseInt(m[1].replace(/(.)\1{3}/g, '$1'), 2) : null;
}
async function schritt(a, s) {
  if (s.startsWith('messen:')) { const [w, titel, inhalt] = s.slice(7).split('|'); a.messungen.push(JSON.parse(await a.schritt('messen', null, w, 15, { titel, inhalt }))); return; }
  if (s.startsWith('steht:')) { const [titel, inhalt] = s.slice(6).split('|'); await a.schritt('steht', null, '', 15, { titel, inhalt }); return; }
  if (s.startsWith('marke:')) { await a.schritt('marke', null, s.slice(6)); await a.bis('Marke auf dem Foto', async () => await liesMarke(a) === +s.slice(6)); return; }
  if (s.startsWith('warte:')) return warte(Math.min(+s.slice(6), 1.5) * 1000);
  if (s === 'ende') return;      // das prüft d2.mjs
  if (s.startsWith('stoere:')) { await a.schritt('stoere', null, s.slice(7)); await a.sage('stoere'); return; }
  if (s === 'stumm') { await a.sage('stumm'); await a.sage('hinten'); await warte(300); await a.sage('vorne'); return; }
  if (s.startsWith('seite:')) { await a.bis(s, async () => a.seiten >= +s.slice(6)); return a.steht(); }
  if (s.startsWith('ohne:')) { const x = await a.schritt('ohne', null, s.slice(5)); if (x) throw Error(x); return; }
  if (s === 'wegwerfen') { await a.sage('wirfweg'); return a.steht(); }
  if (s.startsWith('text:')) return a.sieht(s.slice(5));
  if (s === 'ja?') { const x = await a.schritt('ja?'); if (x) throw Error(x); return; }
  const [tu, ...w] = s.split('=');
  await a.k(tu, w.length ? w.join('=') : undefined);
}
// Die Messung selbst: Sie misst nie den falschen Bildschirm, auch nicht den Zwischenstand
const kommtNie = async f => { try { return await f(); } catch (e) { return String(e).match(/noch nicht[^)|]*/)?.[0].trim() ?? String(e); } };
faelle['Messung nur auf dem richtigen Bildschirm, Schrift'] = async ({ oeffne, p }) => {
  const a = await oeffne({ flaeche: [375, 667] }), miss = (titel, inhalt) => kommtNie(() => a.schritt('messen', null, 'x', 1, { titel, inhalt }));
  p('kein Foto mit Marke, bevor etwas dastand', /^noch nicht/.test(await kommtNie(() => a.schritt('marke', null, '1', 1))) && await liesMarke(a) === null);
  const falsch = await miss('Verlauf');
  p('auf „Heute“ misst sie „Verlauf“ nicht', falsch === 'noch nicht, vorne steht „Heute“, Reiter „Heute“', falsch);
  const ohne = await miss();
  p('ohne Titel misst sie nie', /^noch nicht, vorne/.test(ohne), ohne);
  p('„Heute“ schon', JSON.parse(await miss('Heute')).titel === 'Heute');
  await a.seite.js('document.querySelector(".tabs [aria-current]").removeAttribute("aria-current"); document.querySelector(".tabs [data-w=daten]").setAttribute("aria-current", "page")');
  const schief = await miss('Heute');
  p('der Reiter muss zum Titel passen', schief === 'noch nicht, vorne steht „Heute“, Reiter „Daten“', schief);
  await a.k('tab', 'verlauf');
  const weg = await kommtNie(() => a.schritt('marke', null, '1', 1));
  p('steht beim Foto etwas anderes da als bei der Messung, gibt es keine Marke', /^noch nicht, vorne steht „Verlauf“/.test(weg) && await liesMarke(a) === null, weg);
  await a.k('tab', 'heute');
  await a.dosis(); await a.k('fragen');
  p('hinter der Rückfrage zählt „Eintragen“ nicht', /^noch nicht, vorne steht „4,0 IE schon abgegeben\?“/.test(await miss('Eintragen')));
  await a.k('ja');
  const vergleich = JSON.parse(await a.schritt('messen', null, 'x', 15, { titel: 'Vergleich', inhalt: 'Loops Vorschlag' }));
  p('der Vergleich erst, wenn Loop gerechnet hat', vergleich.titel === 'Vergleich' && !/Loop rechnet noch/.test(await a.text()));
};
// Mitten der Tasten am iPhone 17, im Lauf 51927861612 von iOS gemeldet: 1 bei 70 | 658,5, 5 bei 201 | 711,6, 0 bei 201 | 817,7. Verglichen werden die Abstände, denn den Rand unten kennt Chrome nicht
faelle['Tasten liegen, wo die Seite es sagt, mit echten Berührungen'] = async ({ oeffne, p }) => {
  const a = await oeffne({ flaeche: [402, 750] }), lies = async () => JSON.parse(await a.schritt('tasten'));
  await a.seite.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  const finger = (art, ...orte) => a.seite.send('Input.dispatchTouchEvent', { type: art, touchPoints: orte.map(([id, [x, y]]) => ({ id, x, y })) });
  await a.k('eintragen');
  await a.k('feld', 'dosis');
  const erst = (await lies()).orte;
  p('alle zwölf Tasten und beide Felder', Object.keys(erst).sort().join(' ') === ', 0 1 2 3 4 5 6 7 8 9 dosis kh weg', Object.keys(erst));
  const weit = (von, nach) => [0, 1].map(i => Math.round(erst[nach][i] - erst[von][i])).join('|');
  p('die Tasten liegen zueinander wie am iPhone', Math.round(erst['1'][0]) === 70 && weit('1', '5') === '131|53' && weit('5', '0') === '0|106', [erst['1'], weit('1', '5'), weit('5', '0')]);
  const falsch = [];
  for (const [feld, zahl] of [['kh', '55'], ['dosis', '4,5'], ['kh', '105'], ['dosis', '0,55'], ['kh', '47'], ['dosis', '12']]) {
    const o = (await lies()).orte[feld];
    await finger('touchStart', [0, o]); await finger('touchEnd'); await warte(60);
    const orte = (await lies()).orte;
    for (const z of zahl) { await finger('touchStart', [1, orte[z]]); await finger('touchEnd'); await warte(30); }
    await warte(100);
    const ist = (await lies())[feld];
    if (ist !== zahl) falsch.push(`${ist} statt ${zahl}`);
  }
  p('getippt, wo sie liegen, kommt jede Zahl an', !falsch.length, falsch);
};
console.log(`${Object.keys(faelle).length} Drehbücher aus D2Tests.swift und SchriftTests.swift`);
await gruppe('Drehbücher', faelle);
