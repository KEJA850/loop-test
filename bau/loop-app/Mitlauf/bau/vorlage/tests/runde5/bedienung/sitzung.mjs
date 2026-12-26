// Startet Chrome nur über die vorhandene Hilfe chrome.mjs (Netz getrennt) und hängt sich für Tasten und Bilder mit an.
import { mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, existsSync } from 'node:fs'; import { join, dirname } from 'node:path'; import { fileURLToPath } from 'node:url'; import { tmpdir } from 'node:os';
export const HIER = dirname(fileURLToPath(import.meta.url)); export const VORLAGE = join(HIER, '..', '..', '..', 'vorlage.html');
const eigen = mkdtempSync(join(tmpdir(), 'bd-')); process.env.TEMP = process.env.TMP = eigen;
const { fuehreAus } = await import('../../beweise/chrome.mjs'), { verbinde } = await import('../../beweise/verbinde.mjs');
const w = ms => new Promise(r => setTimeout(r, ms));
export async function sitzung(tu, { datei = VORLAGE, b = 1100, h = 1000, mobil = false } = {}) {
  const lauf = fuehreAus('await new Promise(r=>globalThis.__fertig=r)', datei); let ende = false; lauf.catch(() => {}).finally(() => ende = true);
  let port; for (let i = 0; i < 100 && !port; i++) { await w(100); for (const d of readdirSync(eigen)) { const f = join(eigen, d, 'p', 'DevToolsActivePort'); if (existsSync(f)) try { port = readFileSync(f, 'utf8').split('\n')[0]; } catch {} } }
  await w(1300);
  const ziel = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type === 'page'), ws = await verbinde(ziel.webSocketDebuggerUrl);
  let n = 0; const offen = {}; ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) { offen[m.id](m); delete offen[m.id]; } };
  const send = (method, params = {}) => new Promise(r => { const id = ++n; offen[id] = r; ws.send(JSON.stringify({ id, method, params })); });
  const js = async t => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: true, returnByValue: true, replMode: true }); if (r.result?.exceptionDetails) throw Error((r.result.exceptionDetails.exception?.description || 'JS') + '\n' + t.slice(0, 200)); return r.result.result.value; };
  const bild = async (clip, scale = 1) => Buffer.from((await send('Page.captureScreenshot', { format: 'png', ...(clip ? { clip: { ...clip, scale } } : {}) })).result.data, 'base64');
  const taste = async (key, mod = 0) => { const v = { Tab: 9, Enter: 13, ' ': 32, Escape: 27 }[key]; const p = { key, code: key === ' ' ? 'Space' : key, windowsVirtualKeyCode: v, modifiers: mod, ...(key === 'Enter' ? { text: '\r' } : key === ' ' ? { text: ' ' } : {}) }; await send('Input.dispatchKeyEvent', { type: 'keyDown', ...p }); await send('Input.dispatchKeyEvent', { type: 'keyUp', ...p }); };
  const tippe = text => send('Input.insertText', { text });
  for (let i = 0; i < 200; i++) { let da; try { da = await js('!!globalThis.__fertig'); } catch {} if (da) break; await w(100); }      // ist der Rechner voll, lädt die Seite länger. Zu früh angefangen, hing der Beweis
  await send('Emulation.setDeviceMetricsOverride', { width: b, height: h, deviceScaleFactor: 1, mobile: false });
  try { return await tu({ send, js, bild, taste, tippe, w }); }
  finally { try { await js('__fertig(1)'); } catch {} ws.close(); await lauf.catch(() => {}); try { rmSync(eigen, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} }
}
