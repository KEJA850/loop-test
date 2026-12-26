// Mein neuerStand (vorlage-loesung.html) gegen einen einfachen Zeitstrahl. node stand_zufall.mjs [vorlage.html]
import { readFileSync } from 'node:fs';
const t = readFileSync(process.argv[2], 'utf8'), a = t.indexOf('const neuerStand = '), code = t.slice(a, t.indexOf('const uhrMerken', a)), st = t.split(/\r?\n/).find(l => l.startsWith('const staende = '));
let JETZT = 0; const { neuerStand, staende } = new Function('uhrzeit', `const JETZT = { valueOf: () => uhrzeit() }, TESTBEGINN = 0, iso = x => +x; ${code} ${st} return { neuerStand, staende };`)(() => JETZT);
let s = 7; const z = n => { s |= 0; s = s + 0x6D2B79F5 | 0; let q = Math.imul(s ^ s >>> 15, 1 | s); q = q + Math.imul(q ^ q >>> 7, 61 | q) ^ q; return ((q ^ q >>> 14) >>> 0) % n; };      // der alte Würfel (letzte Stellen eines einfachen Zählers) mischte schlecht und fand 0 von 41 Fehlern
 const arten = {}; let laeufe = 0, mit = 0;
for (let lauf = 0; lauf < 40000; lauf++) {
  JETZT = 1; const alt = [], N = 100; let jetzt = 'a', soll = Array(N).fill('a'), vorher = null, folge = [], ber = 0; const benutzt = new Set([0]);
  const setze = (wert, ab, b) => { if (!b) vorher = soll.slice(); soll = vorher.map((w, i) => i >= ab ? wert : w); neuerStand(alt, jetzt, wert, ab); jetzt = wert; folge.push(`${wert}@${ab}${b ? ' (nur Zeit)' : ''} um ${JETZT}`); };
  for (let i = 0; i < 2 + z(5); i++) { JETZT += 5 + z(12); if (JETZT >= N) break; if (folge.length && z(3) === 0) { ber++; { let ab = z(JETZT + 1); while (benutzt.has(ab)) ab = z(JETZT + 1); benutzt.add(ab); setze(jetzt, ab, true); } } else { const w = 'abcd'.replace(jetzt, '')[z(3)]; let ab = z(2) ? JETZT : z(JETZT + 1); while (benutzt.has(ab)) ab = z(JETZT + 1); benutzt.add(ab); setze(w, ab, false); } }
  laeufe++; if (ber) mit++; const l = staende(alt, jetzt), gilt = x => l.filter(q => q.ab <= x).at(-1).wert, f = soll.findIndex((w, i) => gilt(i) !== w);
  if (f >= 0) (arten[folge.length] ||= []).push([folge.join(' | '), `bei ${f}: soll ${soll[f]}, Datei ${gilt(f)}`]);
}
console.log(laeufe, 'Folgen, davon mit Berichtigung', mit, '| falsch:', Object.values(arten).flat().length); for (const k in arten) console.log(k, 'Schritte:', arten[k].length, arten[k].slice(0, 2)); process.exit(Object.keys(arten).length ? 1 : 0);
