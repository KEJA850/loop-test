// Spielt jedes Drehbuch aus d2/UITests/D2Tests.swift in Chrome. So fällt ein falscher Knopf oder Satz auf, bevor ein Mac startet
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gruppe, hier, warte } from './huelle.mjs';

const swift = readFileSync(join(hier, '..', 'd2', 'UITests', 'D2Tests.swift'), 'utf8');
const literal = t => JSON.parse(`"${t}"`);
const eingabe = literal(swift.match(/static let eingabe = "(.*)"/)[1]);
const buchung = eingabe + literal(swift.match(/static let buchung = eingabe \+ "(.*)"/)[1]);
const rechne = t => [...t.matchAll(/Self\.(eingabe|buchung)|"((?:[^"\\]|\\\(\w+\))*)"/g)].map(m => m[1] === 'eingabe' ? eingabe : m[1] === 'buchung' ? buchung : m[2]).join('');
const faelle = {};
let test = '';
for (const zeile of swift.split('\n')) {
  test = zeile.match(/func (\w+)\(/)?.[1] ?? test;
  const m = zeile.match(/starte\((?:neu: "(\w+)"(?:, )?)?(?:drehbuch: ((?:Self\.\w+|"[^"]*")(?: \+ "[^"]*")*))/);
  if (!m?.[2]) continue;
  const text = rechne(m[2]);
  const inhalt = m[1] ?? '4';
  for (const ansicht of text.includes('\\(ansicht)') ? ['heute', 'verlauf', 'daten', 'einstellungen'] : ['']) {
    const buch = text.replace('\\(ansicht)', ansicht);
    faelle[`${test}${ansicht && ' ' + ansicht}: ${buch.length > 70 ? '…' + buch.slice(-70) : buch}`] = async ({ oeffne }) => {
      const a = await oeffne({ inhalt });
      // Ohne „neu“ läuft es nach einer beendeten Buchung weiter. Hier zuerst eine Dosis mit offener Frage
      if (!m[1]) { for (const s of buchung.split(';')) await schritt(a, s); await warte(600); await a.neustart(); await a.steht(20); }
      for (const s of buch.split(';')) await schritt(a, s);
    };
  }
}
async function schritt(a, s) {
  if (s.startsWith('warte:')) return warte(Math.min(+s.slice(6), 1.5) * 1000);
  if (s === 'ende' || s === 'stumm') return;      // das prüft d2.mjs
  if (s === 'wegwerfen') { await a.sage('wirfweg'); return a.steht(); }
  if (s.startsWith('text:')) return a.sieht(s.slice(5));
  if (s === 'ja?') { await warte(700); if ((await a.zeige()).frage) await a.k('ja'); return; }
  const [tu, ...w] = s.split('=');
  await a.k(tu, w.length ? w.join('=') : undefined);
}
console.log(`${Object.keys(faelle).length} Drehbücher aus D2Tests.swift`);
await gruppe('Drehbücher', faelle);
