// Alle Prüfungen der Vorlage gleichzeitig: node tests/alle.mjs [Pfad zur vorlage.html]
import { spawn } from 'node:child_process'; import { mkdtempSync, readFileSync, writeFileSync, rmSync, readdirSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), seite = pathToFileURL(resolve(process.argv[2] || join(hier, '..', 'vorlage.html'))).href;
const lauf = name => new Promise(fertig => {
  const o = mkdtempSync(join(tmpdir(), 'vorlage-')); const quelle = n => readFileSync(join(hier, n), 'utf8'); writeFileSync(join(o, 'wege.js'), name === 'neues' ? quelle('wege.js').split('\n').filter(z => /^const (out|q|k|txt|neu|dosis)=/.test(z)).join('\n') + '\n' + quelle('neues.js') : quelle('wege.js'));
  const p = spawn(process.execPath, [join(hier, (name === 'neues' ? 'wege' : name) + '.mjs'), seite, o.replaceAll('\\', '/')]); let t = '';
  p.stdout.on('data', d => t += d); p.stderr.on('data', d => t += d);
  let zu = false; const uhr = setTimeout(() => { zu = true; p.kill(); }, 120000);
  p.on('close', () => { clearTimeout(uhr); try { rmSync(o, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} let e; try { e = JSON.parse(t); } catch { return fertig({ name, fehler: [(zu ? 'Prüfung abgebrochen nach 120 Sekunden: ' : 'Prüfung abgebrochen: ') + t.split('\n').map(z => z.slice(0, 300)).join('\n').slice(0, 4000)], ok: 0 }); }
    const f = [...e.fehler]; let ok = 0;
    for (const k of ['wege', 'aussen']) if (e[k]) { f.push(...e[k].fehler); ok += e[k].ok; }
    if (name === 'foto') { for (const k of ['weiss.png', 'schwarz.jpg']) for (const [d, w] of Object.entries(e[k]?.kontrast || { fehlt: '0' })) parseFloat(w) >= 4.5 ? ok++ : f.push(`Kontrast ${k} ${d}: ${w}`);
      const soll = { kaputt: /nicht öffnen/.test(e.kaputt?.text) && !e.kaputt.bild, neustart: e.nachNeustart?.bild === true && /zitrone dunkel bild/.test(e.nachNeustart.klasse), entfernt: e.entfernt?.var === 'none' && !/bild/.test(e.entfernt.klasse), weg: e.weg?.note === 'passend' && !e.weg.quer };
      for (const [k, v] of Object.entries(soll)) v ? ok++ : f.push('Foto: ' + k); }
    fertig({ name, fehler: f, ok }); });
});
// Früher bewiesene Fehler: Jede Datei prüft, dass einer davon wegbleibt. Ausgang 1 heißt, er ist wieder da.
const start = (ordner, args, zeit = 200000) => new Promise(fertig => { const p = spawn(process.execPath, args, { cwd: join(hier, ordner) }); let t = ''; p.stdout.on('data', d => t += d); p.stderr.on('data', d => t += d); let zu = false; const uhr = setTimeout(() => { zu = true; p.kill(); }, zeit); p.on('close', c => { clearTimeout(uhr); fertig(zu ? [1, t + `\nFEHLER abgebrochen nach ${zeit / 1000} Sekunden`] : [c, t]); }); });
const alleBeweise = async () => { const namen = readdirSync(join(hier, 'beweise')).filter(n => /^f\d+.*\.mjs$/.test(n)), f = []; let ok = 0; const datei = fileURLToPath(seite);
  await Promise.all(Array.from({ length: Math.min(4, +(process.env.GLEICHZEITIG || 4)) }, async () => { while (namen.length) { const n = namen.shift(), [c, t] = await start('beweise', [n, datei]); c === 0 ? ok++ : f.push(n + ': ' + t.replace(/\s+/g, ' ').slice(0, 180)); } }));
  return { name: 'frühere Fehler', fehler: f, ok }; };
const aussehen = async () => { const [c, t] = await start('beweise-aussehen', ['beweis.mjs', 'alle', fileURLToPath(seite)]); return { name: 'früheres Aussehen', fehler: c ? [...t.split('\n').filter(z => /^(FEHLER|ABBRUCH)/.test(z)), 'nicht alles bestanden'] : [], ok: (t.match(/^ok/gm) || []).length }; };
// GRENZE=1800 node alle.mjs …: so viele Sekunden haben alle Prüfrunden zusammen. Werden sie abgebrochen, ist das immer rot, auch wenn bis dahin keine fehlschlug
const GRENZE = 1000 * (+process.env.GRENZE || 400);
const runde5 = async () => { const [c, t] = await start('.', ['runden.mjs', fileURLToPath(seite)], GRENZE); return { name: 'Prüfrunden', fehler: c ? t.split('\n').filter(z => !/^ok/.test(z)) : [], ok: (t.match(/^ok/gm) || []).length }; };
const daten = async () => { const [c, t] = await start('.', ['daten.mjs', fileURLToPath(seite)]), n = +(t.match(/(\d+) Angaben gleich/)?.[1] || 0); return { name: 'Datendatei', fehler: c ? t.split('\n').filter(z => /FEHLER|Error/.test(z)).concat(n ? [] : [t.slice(0, 200)]) : [], ok: n }; };
const trennung = async () => { const [c, t] = await start('.', ['trennung.mjs']); return { name: 'Trennung', fehler: c ? t.split('\n').filter(z => /FEHLER|Error/.test(z)) : [], ok: (t.match(/^  ok/gm) || []).length }; };
const SOLL = { Trennung: 42, Datendatei: 300, 'Prüfrunden': 373, wege: 130, neues: 142, aussen: 46, foto: 20, 'frühere Fehler': 21, 'früheres Aussehen': 10 };   // weniger heißt: etwas lief gar nicht
const nur = (process.argv[3] || '').split(',').filter(Boolean), will = n => !nur.length || nur.includes(n);   // node alle.mjs <vorlage> wege,neues startet nur diese Teile
const erg = [...await Promise.all([...['wege', 'neues', 'aussen', 'foto'].filter(will).map(lauf), ...(will('runden') ? [runde5()] : [])]), ...await Promise.all([...(will('frueher') ? [alleBeweise(), aussehen()] : [])]), ...(will('daten') ? [await daten()] : []), ...(will('trennung') ? [await trennung()] : [])];
for (const e of erg) { if (e.ok + e.fehler.length < SOLL[e.name]) e.fehler.push(`nur ${e.ok} von ${SOLL[e.name]} gelaufen`); console.log(`${e.fehler.length ? 'FEHLER' : 'ok    '} ${e.name}: ${e.ok} bestanden, ${e.fehler.length} Fehler`); e.fehler.forEach(f => console.log('   ' + String(f).slice(0, 200))); }
process.exit(erg.some(e => e.fehler.length) ? 1 : 0);
