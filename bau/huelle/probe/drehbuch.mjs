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
    const buch = text.replace('\\(ansicht)', ansicht);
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
    for (const s of buch.split(';')) await schritt(a, s);
    p('so oft gemessen wie verlangt', a.messungen.length === buch.split('messen:').length - 1, a.messungen.length);
    for (const m of a.messungen) {
      p(`${m.name}: Schrift ${schrift}`, m.schrift === schrift, m.schrift);
      p(`${m.name}: auf dem Gerät und auf 320 x 568 gemessen`, m.messungen.map(f => f.breite + 'x' + f.hoehe).join() === '375x667,320x568', m.messungen);
      for (const f of m.messungen) p(`${m.name}, ${f.breite} x ${f.hoehe}, Schrift ${schrift}`, !f.anzahl, f.maengel);
    }
  };
}
async function schritt(a, s) {
  if (s.startsWith('messen:')) { a.messungen.push(JSON.parse(await a.schritt('messen', null, s.slice(7)))); return; }
  if (s.startsWith('warte:')) return warte(Math.min(+s.slice(6), 1.5) * 1000);
  if (s === 'ende') return;      // das prüft d2.mjs
  if (s === 'stumm') { await a.sage('stumm'); await a.sage('hinten'); await warte(300); await a.sage('vorne'); return; }
  if (s.startsWith('seite:')) { await a.bis(s, async () => a.seiten >= +s.slice(6)); return a.steht(); }
  if (s.startsWith('ohne:')) { const x = await a.schritt('ohne', null, s.slice(5)); if (x) throw Error(x); return; }
  if (s === 'wegwerfen') { await a.sage('wirfweg'); return a.steht(); }
  if (s.startsWith('text:')) return a.sieht(s.slice(5));
  if (s === 'ja?') { const x = await a.schritt('ja?'); if (x) throw Error(x); return; }
  const [tu, ...w] = s.split('=');
  await a.k(tu, w.length ? w.join('=') : undefined);
}
console.log(`${Object.keys(faelle).length} Drehbücher aus D2Tests.swift und SchriftTests.swift`);
await gruppe('Drehbücher', faelle);
