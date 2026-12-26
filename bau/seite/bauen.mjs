// Baut mitlauf-design/vorlage.html aus den Teilen in diesem Ordner. So gibt es nie zwei Fassungen der Regeln
// node bauen.mjs            prüft und schreibt die Vorlage und die Seite für die App (bau/seite/app/)
// node bauen.mjs --nur-sehen    schreibt nichts, Ausgang 1, wenn die Vorlage nicht genau zu den Teilen passt
import { readFileSync, writeFileSync, existsSync, mkdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { pruefe, pruefeApp } from './pruefen.mjs';

const hier = dirname(fileURLToPath(import.meta.url));
const ziel = join(hier, '../../mitlauf-design/vorlage.html');
const liesDatei = name => readFileSync(join(hier, name), 'utf8').replace(/\r\n/g, '\n');
const lies = liesDatei;

export function baue() {
  let html = lies('pc.html');
  const teile = { '/*SEITE*/': 'seite.css', '/*PC*/': 'pc.css', '//GESPIELT': 'gespielt.js', '//REGELN': 'regeln.js' };
  for (const [stelle, datei] of Object.entries(teile)) {
    if (html.split(stelle).length !== 2) throw Error(`pc.html: „${stelle}“ muss genau einmal vorkommen`);
    html = html.replace(stelle, () => lies(datei).trimEnd());
  }
  return html.replace('<!DOCTYPE html>\n', '<!DOCTYPE html>\n<!-- Gebaut aus bau/seite mit bauen.mjs. Nicht hier ändern, sonst ist es beim nächsten Bauen weg -->\n');
}

// Die Seite für die App: dieselben Regeln, davor und dahinter die Brücke. Drei Dateien, die nebeneinander im App-Paket liegen
// `statt`: andere Texte für einzelne Dateien, für absichtliche Fehler (probe/mutanten.mjs)
export function baueApp(statt = {}) {
  const lies = name => statt[name] ?? liesDatei(name);
  const hinweis = 'Gebaut aus bau/seite mit bauen.mjs. Nicht hier ändern';
  const code = [lies('vor.js'), lies('regeln.js'), lies('nach.js')].map(t => t.trimEnd()).join('\n') + '\n';
  const css = lies('seite.css').trimEnd() + '\n' + lies('app.css');
  if (code.split('SEITE-OHNE-BAU').length !== 2) throw Error('nach.js: Die Stelle für die Fassung muss genau einmal vorkommen');
  const fassung = createHash('sha256').update(code + css).digest('hex').slice(0, 12);
  return {
    'index.html': lies('app.html').replace('<!DOCTYPE html>\n', `<!DOCTYPE html>\n<!-- ${hinweis} -->\n`),
    'seite.css': `/* ${hinweis} */\n${css}`,
    'seite.js': `/* ${hinweis} */\n${code.replace('SEITE-OHNE-BAU', () => fassung)}`
  };
}

if (process.argv[1] && fileURLToPath(import.meta.url).toLowerCase() === process.argv[1].toLowerCase()) {
  const maengel = [...pruefe(lies('regeln.js'), lies('gespielt.js')), ...pruefeApp(lies('regeln.js'), lies('vor.js'), lies('nach.js'), lies('gespielt.js'), lies('app.html'), lies('seite.css'))];
  if (maengel.length) {
    console.log('Nicht gebaut. Hier steckt noch etwas, das nicht dorthin gehört:\n' + maengel.map(m => '  ' + m).join('\n'));
    process.exit(1);
  }
  const neu = baue();
  const alt = existsSync(ziel) ? readFileSync(ziel, 'utf8') : '';
  if (process.argv.includes('--nur-sehen')) {
    const app = Object.entries(baueApp()).every(([name, inhalt]) => existsSync(join(hier, 'app', name)) && readFileSync(join(hier, 'app', name), 'utf8') === inhalt);
    console.log(neu === alt ? 'Die Vorlage passt zu den Teilen.' : 'Die Vorlage passt NICHT zu den Teilen in bau/seite.');
    console.log(app ? 'Die Seite für die App passt zu den Teilen.' : 'Die Seite für die App passt NICHT zu den Teilen in bau/seite.');
    process.exit(neu === alt && app ? 0 : 1);
  }
  writeFileSync(ziel, neu);
  mkdirSync(join(hier, 'app'), { recursive: true });
  for (const [name, inhalt] of Object.entries(baueApp())) writeFileSync(join(hier, 'app', name), inhalt);
  console.log(`Gebaut: ${neu.split('\n').length} Zeilen${neu === alt ? ', unverändert' : ''}`);
}
