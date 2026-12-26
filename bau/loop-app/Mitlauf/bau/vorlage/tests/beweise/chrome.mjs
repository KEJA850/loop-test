// Eigener Chrome ohne Fenster. fuehreAus(js, seite) lädt die Seite frisch und gibt das Ergebnis von js zurück.
import { verbinde } from './verbinde.mjs'; import { spawn } from 'node:child_process'; import { mkdtempSync, rmSync, existsSync, readFileSync, writeFileSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, dirname, resolve } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
export const hier = dirname(fileURLToPath(import.meta.url));
export const standard = join(hier, '..', '..', 'vorlage.html');
// Der nächste Ordner loop-auswertung weiter oben. So laufen die Prüfungen auch in einer Kopie, die tiefer liegt
export const pcOrdner = (() => { for (let o = hier; ; o = dirname(o)) { const p = join(o, 'loop-auswertung'); if (existsSync(join(p, 'auswerten.py'))) return p; if (dirname(o) === o) return join(hier, '..', '..', '..', 'loop-auswertung'); } })();
export async function fuehreAus(code, datei = standard, vorab = '') {
  const o = mkdtempSync(join(tmpdir(), 'bedienung-'));
  const c = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost', '--disable-background-networking', '--disable-component-update', '--disable-gpu', '--no-first-run', '--remote-debugging-port=0', `--user-data-dir=${o}/p`, '--window-size=1100,1000', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  try {
    const ws0 = await new Promise(r => { let t = ''; c.stderr.on('data', d => { t += d; const m = t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
    const ziel = (await (await fetch(`http://127.0.0.1:${new URL(ws0).port}/json`)).json()).find(x => x.type === 'page');
    const ws = await verbinde(ziel.webSocketDebuggerUrl);
    let n = 0; const offen = {}, konsole = [];
    ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) offen[m.id](m); else if (m.method === 'Runtime.exceptionThrown') konsole.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text); else if (m.method === 'Runtime.consoleAPICalled' && ['error', 'warning'].includes(m.params.type)) konsole.push(m.params.args.map(a => a.value || a.description).join(' ')); };
    const send = (method, params = {}) => new Promise(r => { const id = ++n; offen[id] = r; ws.send(JSON.stringify({ id, method, params })); });
    await send('Runtime.enable'); await send('Page.enable'); await send('Emulation.setFocusEmulationEnabled', { enabled: true }); await send('Page.navigate', { url: pathToFileURL(resolve(datei)).href + (process.env.ABSTAND ? '#abstand=' + process.env.ABSTAND : '') }); await new Promise(r => setTimeout(r, 900));
    const js = async t => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: true, returnByValue: true, replMode: true }); if (r.result.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description || 'JS'); return r.result.result.value; };
    // Auf einem vollen Rechner reichen die 900 ms oben nicht
    for (let i = 0; i < 200 && !await js('document.readyState === "complete" && typeof zeichne === "function" && !!T?.children.length').catch(() => false); i++) await new Promise(r => setTimeout(r, 50));
    await js('if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0');      // Loop rechnet in den Prüfungen sofort, außer eine steuert das Warten selbst
    if (vorab) await js(vorab);
    // AUFNAHME=<Datei>: jeden Klickweg mitschreiben, damit ihn bau/seite/probe über die Brücke nachspielen kann
    if (process.env.AUFNAHME) await js(readFileSync(join(hier, '../../../bau/seite/probe/pc-aufnahme.js'), 'utf8'));
    const wert = await js(code);
    if (process.env.AUFNAHME) writeFileSync(process.env.AUFNAHME, JSON.stringify(await js('AUFNAHME.hol()')));
    ws.close(); return { wert, konsole };
  } finally { c.kill(); await new Promise(r => setTimeout(r, 300)); try { rmSync(o, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} }
}
