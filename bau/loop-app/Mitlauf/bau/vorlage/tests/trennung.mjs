// Passt die Vorlage zu den Teilen in bau/seite, und schlägt pruefen.mjs wirklich an? Braucht keinen Browser
// node trennung.mjs        zeigt jede Zeile, Ausgang 1 bei Fehlern
import { readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const hier = dirname(fileURLToPath(import.meta.url));
const seite = join(hier, '../../bau/seite');
const { baue, baueApp } = await import(pathToFileURL(join(seite, 'bauen.mjs')).href);
const { pruefe, pruefeApp } = await import(pathToFileURL(join(seite, 'pruefen.mjs')).href);
const lies = name => readFileSync(join(seite, name), 'utf8');
const regeln = lies('regeln.js');
const gespielt = lies('gespielt.js');

const erg = [];
const sag = (was, gut, mehr = '') => erg.push([was, gut, mehr]);

sag('Vorlage ist genau aus den Teilen gebaut', baue() === readFileSync(join(hier, '../vorlage.html'), 'utf8'), 'node bau/seite/bauen.mjs');
const sauber = pruefe(regeln, gespielt);
sag('regeln.js ist sauber', !sauber.length, sauber.join(' | '));

// Absichtliche Fehler: [Name, was die Prüfung sagen muss, Text davor, Text danach]
const FEHLER = [
  ['Uhrzeit im Text', 'gespielte Uhrzeit', 'gegen ${uhr(q.erster)}', 'gegen 13:05'],
  ['Uhrzeit gerechnet', 'gespielte Uhrzeit', 'const pumpeGleich = ', 'const FRUEH = 12 * 60 + 41;\nconst pumpeGleich = '],
  ['Uhr fest gestellt', 'gespielte Uhrzeit', 'JETZT = neu;', 'JETZT = 761;'],
  ['Datum im Text', 'gespielter Tag', 'App läuft am ${ablauf()} ab', 'App läuft am 23. März 2027 ab'],
  ['Datum gerechnet', 'gespielter Tag', 'new Date(n * 864e5).toISOString()', 'new Date(Date.UTC(2026, 11, 23) + n).toISOString()'],
  ['Datum kurz', 'gespielter Tag', '${datumKurz(tagNr(abs(e)))}', '23.12.'],
  ['Eintrag mit Tagesname', 'Tagesname im Eintrag', 'const abs = e => e.zeit;', 'const abs = e => e.zeit - (e.tag === "Gestern" ? 1440 : 0);'],
  ['Tagesname als Schlüssel', 'Tagesname als Schlüssel', 'const abs = e => e.zeit;', 'const abs = e => e.zeit, VOR = { Heute: 0, Gestern: 1440 };'],
  ['Pumpenuhr minus 60', 'feste 60 bei der Uhr', 'galt(W.uhrAlt, W.pumpenuhr.abstand, t), abstandUm(t))', 'galt(W.uhrAlt, W.pumpenuhr.abstand, t), 60)'],
  ['Neuer Abstand aus 60', 'feste 60 bei der Uhr', 'neu = hier(JETZT) - vor', 'neu = 60 - vor'],
  ['„Ja, dieselbe“ ist 60', 'feste 60 bei der Uhr', 'abstand: hier(JETZT) }; hoch()', 'abstand: 60 }; hoch()'],
  ['Vergleich mit 60', 'feste 60 bei der Uhr', '!uhrzeitDiff(W.pumpenuhr.abstand, hier(JETZT));', '!uhrzeitDiff(W.pumpenuhr.abstand, 60);'],
  ['Ortszeit mit 60', 'feste 60 bei der Uhr', 'NULLPUNKT + t + abstandUm(t)', 'NULLPUNKT + t + 60'],
  ['Einzelne Lage', 'alte einzelne Lage', 'IST("unlesbar")', 'W.lage === "unlesbar"'],
  ['Auswahl am PC', 'alte einzelne Lage', 'IST("unlesbar")', 'LAGE.value === "unlesbar"'],
  ['Erfundener Zuckerwert', 'erfundener Sensorwert', '`Letzter Wert${alter(zucker().letzter.zeit) || " " + zucker().letzter.wert}`', '"Letzter Wert vor 23 Min."'],
  ['Zucker ohne Prüfung mit der eigenen Uhr', 'ungeprüfter Zucker', 'includes(zucker().zustand)', 'includes(ZUCKER().zustand)'],
  ['Erfundene Angabe', 'erfundene Angabe', '${ANGABE().fassung}', 'Testfassung 1'],
  ['Adresse im Netz', 'Adresse im Netz', 'const abs = e => e.zeit;', 'const abs = e => e.zeit, WO = "https://beispiel.invalid";'],
  ['Name aus dem gespielten Teil', '„werteReihe“ ist nirgends erklärt', 'const reihe = KURVE()', 'const reihe = werteReihe()'],
  ['Tippfehler im Namen', '„abstandUmm“ ist nirgends erklärt', 'NULLPUNKT + t + abstandUm(t)', 'NULLPUNKT + t + abstandUmm(t)']
];
for (const [name, soll, alt, neu] of FEHLER) {
  if (!regeln.includes(alt)) { sag('Absichtlicher Fehler: ' + name, false, 'Stelle nicht gefunden: ' + alt); continue; }
  const m = pruefe(regeln.replace(alt, () => neu), gespielt);
  sag('Absichtlicher Fehler: ' + name, m.some(x => x.includes(soll)), m.join(' | ') || 'nichts bemerkt');
}
const anders = (alt, neu) => { if (!gespielt.includes(alt)) sag('Stelle in gespielt.js nicht gefunden', false, alt); return gespielt.replace(alt, neu); };
const ohne = pruefe(regeln, anders('const KURVE = ', 'const KURVEN = '));
sag('Absichtlicher Fehler: In gespielt.js fehlt ein Name', ohne.some(x => x.includes('„KURVE“')), ohne.join(' | '));
const doppelt = pruefe(regeln, gespielt + '\nconst uhrzeit = () => "";');
sag('Absichtlicher Fehler: Name in beiden Dateien', doppelt.some(x => x.includes('beiden Dateien')), doppelt.join(' | '));
const hilfe = pruefe(regeln, anders('W.eintraege[0].id : null', 'neuest().id : null'));
sag('Absichtlicher Fehler: gespielt.js benutzt eine Hilfe der Prüfungen', hilfe.some(x => x.includes('neuest')), hilfe.join(' | '));
// Ein Kommentar darf Beispiele enthalten
sag('Beispiel im Kommentar stört nicht', !pruefe(regeln.replace('const abs = e => e.zeit;', 'const abs = e => e.zeit;      // zum Beispiel 12:41 am 23. Dezember'), gespielt).length);

// Die Seite für die App: keine Zeile Gespieltes, kein Netz, kein eigener Speicher
const teile = Object.fromEntries(['vor.js', 'nach.js', 'app.html', 'seite.css'].map(n => [n, lies(n)]));
const app = (statt = {}) => { const t = { ...teile, 'regeln.js': regeln, ...statt }; return pruefeApp(t['regeln.js'], t['vor.js'], t['nach.js'], gespielt, t['app.html'], t['seite.css']); };
sag('Die Seite für die App ist sauber', !app().length, app().join(' | '));
const gebaut = baueApp();
sag('Die gebaute Seite für die App passt zu den Teilen', Object.entries(gebaut).every(([n, t]) => readFileSync(join(seite, 'app', n), 'utf8') === t), 'node bau/seite/bauen.mjs fehlt');
sag('In der App stehen die Regeln Zeichen für Zeichen', gebaut['seite.js'].includes(regeln.trimEnd()) && baue().includes(regeln.trimEnd()), 'regeln.js ist verändert');
for (const [name, datei, dazu, soll] of [
  ['App merkt sich etwas im Browser', 'nach.js', '\nlocalStorage.setItem("x", 1);', 'Speicher im Browser'],
  ['App fragt ins Netz', 'nach.js', '\nfetch("daten.json");', 'Netz'],
  ['Adresse im Netz', 'vor.js', '\nconst A1 = "https://beispiel.at";', 'Adresse im Netz'],
  ['App lädt sich selbst neu', 'nach.js', '\nlocation.reload();', 'Neu laden'],
  ['Text als Programm', 'nach.js', '\neval("1");', 'Text als Programm'],
  ['Kennung aus Math.random', 'vor.js', '\nconst A2 = Math.random();', 'Zufall ohne crypto'],
  ['Gespielter Kern in der App', 'vor.js', '\nconst KERN = {};', 'gespielt'],
  ['Name zweimal', 'nach.js', '\nconst uhrzeit = 1;', 'gibt es zweimal'],
  ['Unbekannter Name', 'nach.js', '\nLAGEX.value;', 'nirgends erklärt'],
  ['Schrift aus dem Netz', 'seite.css', '\n@import url("//x");', 'aus dem Netz']
]) sag('Absichtlicher Fehler: ' + name, app({ [datei]: teile[datei] + dazu }).some(m => m.includes(soll)), 'nichts bemerkt');
sag('Absichtlicher Fehler: In vor.js fehlt ein Name', app({ 'vor.js': teile['vor.js'].replace('const KURVE = ', 'const KURVEN = ') }).some(m => m.includes('„KURVE“')), 'nichts bemerkt');
sag('Absichtlicher Fehler: iOS darf hineinzoomen', app({ 'app.html': teile['app.html'].replace(', maximum-scale=1', '') }).some(m => m.includes('maximum-scale')), 'nichts bemerkt');

for (const [was, gut, mehr] of erg) console.log(`${gut ? '  ok    ' : '  FEHLER'} ${was}${gut ? '' : '\n         ' + mehr}`);
const rot = erg.filter(e => !e[1]).length;
console.log(`${erg.length - rot} bestanden, ${rot} Fehler`);
process.exitCode = rot ? 1 : 0;
