// Prüft, dass in regeln.js nichts Gespieltes steckt und dass die Umwelt vollständig ist. Bricht den Bau ab, wenn etwas nicht stimmt
// node pruefen.mjs     Ausgang 1 bei Mängeln. Dass die Prüfung auch anschlägt, zeigt mitlauf-design/tests/trennung.mjs
import { readFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const hier = dirname(fileURLToPath(import.meta.url));

// Was der Browser und JavaScript von selbst mitbringen
const VORHANDEN = new Set(['Array', 'Boolean', 'Date', 'Error', 'Infinity', 'JSON', 'Map', 'Math', 'NaN', 'Number', 'Object', 'Promise', 'ResizeObserver', 'Set', 'String', 'Node', 'clearTimeout', 'console', 'document', 'getComputedStyle', 'matchMedia', 'parseFloat', 'performance', 'setTimeout', 'structuredClone', 'undefined', 'window']);

// Muster, die in den Regeln nie vorkommen dürfen. Kommentare zählen nicht, dort stehen Beispiele
const MONAT = 'Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember';
const VERBOTEN = [
  ['gespielte Uhrzeit', /(?<![\d:])(?:[01]?\d|2[0-3]):[0-5]\d(?!\d)/g],
  ['gespielte Uhrzeit', /\b12 \* 60\b|\b761\b/g],
  ['gespielte Uhrzeit', /JETZT\s*=\s*\d/g],
  ['gespielter Tag', /\b20[2-9]\d\b/g],
  ['gespielter Tag', /Date\.UTC\(\s*\d/g],
  ['gespielter Tag', new RegExp(`\\b\\d{1,2}\\. (?:${MONAT})`, 'g')],
  ['gespielter Tag', /\b\d{1,2}\.\d{1,2}\.(?!\d*\s*(?:IE|g\b))/g],
  ['Tagesname als Schlüssel', /\b(?:Heute|Gestern|Vorgestern): ?\{?-?\d/g],
  ['Tagesname im Eintrag', /\b\w\.tag\b/g],
  ['feste 60 bei der Uhr', /\babstand\w*(?:\([^()]*\))?\s*(?:[-+:=]|[!=]==)\s*60\b/gi],
  ['feste 60 bei der Uhr', /\b60\s*[-+]\s*(?:vor|v|W\.pumpenuhr\S*|abstand\w*)\b/gi],
  ['feste 60 bei der Uhr', /(?:galt\([^;]*?\)|ortszeit\([^()]*\)|NULLPUNKT[^;)]{0,20})\s*[-+]\s*60\b/g],
  ['feste 60 bei der Uhr', /uhrzeitDiff\((?:60\b|(?:[^(),]|\([^()]*\))*,\s*60\))/g],
  ['alte einzelne Lage', /\bW\.lage\b|\bLAGE\b/g],
  ['erfundener Sensorwert', /vor (?!15 Min|30 Min)\d+ Min(?:\.|uten)/g],
  ['ungeprüfter Zucker, die Regeln fragen zucker()', /ZUCKER\(\)(?!, gilt)/g],
  ['erfundene Angabe', /Testfassung \d|\d,\d MB|\b1\.390\b/g],
  ['Adresse im Netz', /https?:/g]
];

// Die Zerlegung des Programmtexts bringt Node mit, sie ist nur mit einem Schalter zu erreichen
// Derselbe Text wird nur einmal zerlegt. trennung.mjs prüft viele Fassungen, von denen sich nur eine Datei unterscheidet
const ZERLEGT = new Map();
function zerlege(code) {
  if (!ZERLEGT.has(code)) ZERLEGT.set(code, zerlegeNeu(code));
  return ZERLEGT.get(code);
}
function zerlegeNeu(code) {
  const p = spawnSync(process.execPath, ['--expose-internals', '--no-warnings', join(hier, 'namen.cjs')], { input: code, encoding: 'utf8', maxBuffer: 1 << 26 });
  if (p.status !== 0) throw Error('Programmtext nicht lesbar: ' + (p.stderr || '').split('\n').find(z => /Error/.test(z)));
  return JSON.parse(p.stdout);
}

// Was in der Seite für die App nie vorkommen darf, auch nicht in vor.js und nach.js
const VERBOTEN_APP = [
  ['Speicher im Browser', /\b(?:localStorage|sessionStorage|indexedDB|caches|cookie)\b/g],
  ['Netz', /\b(?:fetch|XMLHttpRequest|WebSocket|EventSource|sendBeacon|importScripts)\b/g],
  ['Adresse im Netz', /(?:https?|wss?):\/\/|\bsrc\s*=\s*["']\/\//g],
  ['Neu laden, das macht die Hülle', /\blocation\b/g],
  ['Text als Programm', /\beval\b|\bnew Function\b/g],
  ['Zufall ohne crypto', /Math\.random/g]
];
const HUELLE = new Set(['crypto', 'Uint8Array', 'requestAnimationFrame']);

// Kommentare durch Leerzeichen ersetzen, dann stimmen die Zeilennummern noch
const ohneKommentare = (text, kommentare) => kommentare.reduce((t, [a, b]) => t.slice(0, a) + t.slice(a, b).replace(/[^\n]/g, ' ') + t.slice(b), text);

export function pruefeApp(regeln, vor, nach, gespielt, html, css) {
  const maengel = [];
  const teile = { 'vor.js': vor, 'regeln.js': regeln, 'nach.js': nach };
  const z = Object.fromEntries(Object.entries(teile).map(([name, t]) => [name, zerlege(t)]));
  const oben = Object.values(z).flatMap(x => x.oben);
  const doppelt = oben.filter((n, i) => oben.indexOf(n) !== i);
  doppelt.forEach(n => maengel.push(`App: „${n}“ gibt es zweimal`));
  umwelt().filter(n => !z['vor.js'].oben.includes(n)).forEach(n => maengel.push(`App: „${n}“ steht in umwelt.md, fehlt aber in vor.js`));
  for (const [name, t] of Object.entries(teile)) {
    const text = ohneKommentare(t, z[name].kommentare);
    for (const [was, muster] of VERBOTEN_APP) for (const m of text.matchAll(muster)) maengel.push(`App, ${name}, Zeile ${text.slice(0, m.index).split('\n').length}: ${was}: ${m[0]}`);
    if (name !== 'regeln.js') for (const [was, muster] of VERBOTEN) if (/gespielt|Tagesname|feste 60|Lage$|erfunden/.test(was)) for (const m of text.matchAll(muster)) maengel.push(`App, ${name}: ${was}: ${m[0]}`);
    for (const [frei] of z[name].frei) if (!VORHANDEN.has(frei) && !HUELLE.has(frei) && !oben.includes(frei)) maengel.push(`App, ${name}: „${frei}“ ist nirgends erklärt`);
  }
  // Kein Name aus gespielt.js, den nicht auch die Umwelt nennt, und nichts aus dem Netz im Kopf und in den Farben
  const nurPC = zerlege(gespielt).oben.filter(n => !umwelt().includes(n) && !oben.includes(n));
  const alles = Object.entries(teile).map(([name, t]) => ohneKommentare(t, z[name].kommentare)).join('\n');
  for (const n of ['NUR_PC', 'KERN', 'LAGE', 'SPRUNG', 'VERLAUF', 'loopWert', 'datenDatei', 'notizDatei']) if (new RegExp(`\\b${n}\\b`).test(alles)) maengel.push(`App: „${n}“ ist gespielt`);
  if (nurPC.length < 20) maengel.push('App: gespielt.js nicht richtig gelesen');
  for (const [name, t] of [['app.html', html], ['seite.css', css]]) if (/https?:|@import|\bsrc="(?!seite\.js")/.test(t.replace(/http-equiv/g, ''))) maengel.push(`App, ${name}: etwas aus dem Netz`);
  for (const muss of ['maximum-scale=1', 'user-scalable=no', 'viewport-fit=cover', "default-src 'none'"]) if (!html.includes(muss)) maengel.push(`App, app.html: „${muss}“ fehlt`);
  return [...new Set(maengel)];
}

export const umwelt = () => [...readFileSync(join(hier, 'umwelt.md'), 'utf8').split('## Was die Regeln der Brücke geben')[0].matchAll(/^\| `([A-Z]+)` \|/gm)].map(m => m[1]);

export function pruefe(regeln, gespielt) {
  const maengel = [];
  const r = zerlege(regeln);
  const g = zerlege(gespielt);
  const namen = umwelt();
  const text = ohneKommentare(regeln, r.kommentare);
  const zeile = stelle => text.slice(0, stelle).split('\n').length;
  for (const [was, muster] of VERBOTEN) {
    for (const m of text.matchAll(muster)) maengel.push(`Zeile ${zeile(m.index)}: ${was}: ${m[0]}`);
  }
  for (const [name, stelle] of r.frei) {
    if (!VORHANDEN.has(name) && !namen.includes(name)) maengel.push(`Zeile ${zeile(stelle)}: „${name}“ ist nirgends erklärt, auch nicht in umwelt.md`);
  }
  for (const name of namen) {
    if (!g.oben.includes(name)) maengel.push(`„${name}“ steht in umwelt.md, fehlt aber in gespielt.js`);
    if (!r.frei.some(([n]) => n === name)) maengel.push(`„${name}“ steht in umwelt.md, die Regeln brauchen es aber nicht`);
    if (r.oben.includes(name)) maengel.push(`„${name}“ kommt von außen und steht trotzdem in regeln.js`);
  }
  for (const [name] of g.frei) {
    if (!VORHANDEN.has(name) && !r.oben.includes(name) && !['location', 'localStorage', 'createImageBitmap', 'encodeURIComponent'].includes(name)) maengel.push(`gespielt.js: „${name}“ ist nirgends erklärt`);
  }
  for (const name of g.oben) if (r.oben.includes(name)) maengel.push(`„${name}“ steht in beiden Dateien`);
  return [...new Set(maengel)];
}

if (process.argv[1] && fileURLToPath(import.meta.url).toLowerCase() === process.argv[1].toLowerCase()) {
  const maengel = pruefe(readFileSync(join(hier, 'regeln.js'), 'utf8'), readFileSync(join(hier, 'gespielt.js'), 'utf8'));
  console.log(maengel.length ? maengel.join('\n') : 'regeln.js ist sauber, die Umwelt ist vollständig.');
  process.exit(maengel.length ? 1 : 0);
}
