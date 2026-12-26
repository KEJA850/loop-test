// Chrome ohne Fenster über CDP, PNG lesen, Kontrast
import { verbinde } from '../beweise/verbinde.mjs'; import { spawn } from 'node:child_process'; import { mkdtempSync, rmSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, dirname } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url'; import { inflateSync } from 'node:zlib';
export const HIER = dirname(fileURLToPath(import.meta.url));
export async function chrome(b = 1100, h = 1000, datei = join(HIER, 'vorlage.html')) {
  const o = mkdtempSync(join(tmpdir(), 'ausseh-'));
  const c = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost', '--disable-background-networking', '--disable-component-update', '--disable-gpu', '--hide-scrollbars', '--remote-debugging-port=0', `--user-data-dir=${o}`, `--window-size=${b},${h}`, 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  const ws0 = await new Promise(r => { let t = ''; c.stderr.on('data', d => { t += d; const m = t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
  const port = new URL(ws0).port, ziel = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type === 'page');
  const ws = await verbinde(ziel.webSocketDebuggerUrl);
  let n = 0; const offen = {}, fehler = []; ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) { offen[m.id]?.(m); delete offen[m.id]; } else if (m.method === 'Runtime.exceptionThrown') fehler.push(m.params.exceptionDetails.exception?.description); };
  const send = (method, params = {}) => new Promise(r => { const id = ++n; offen[id] = r; ws.send(JSON.stringify({ id, method, params })); });
  const js = async t => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: true, returnByValue: true, replMode: true }); if (r.result?.exceptionDetails) throw Error((r.result.exceptionDetails.exception?.description || 'JS') + '\n' + t.slice(0, 200)); return r.result.result.value; };
  const w = ms => new Promise(r => setTimeout(r, ms));
  await send('Runtime.enable'); await send('Page.enable'); await send('Emulation.setDeviceMetricsOverride', { width: b, height: h, deviceScaleFactor: 1, mobile: false });
  await send('Page.navigate', { url: pathToFileURL(datei).href + (process.env.ABSTAND ? '#abstand=' + process.env.ABSTAND : '') }); await w(700); await send('Runtime.evaluate', { expression: 'if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0' });
  const bild = async (clip, scale = 1) => Buffer.from((await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false, ...(clip ? { clip: { ...clip, scale } } : {}) })).result.data, 'base64');
  const zu = async () => { ws.close(); const aus = new Promise(r => c.on('close', r)); c.kill(); await aus; try { rmSync(o, { recursive: true, force: true, maxRetries: 8, retryDelay: 200 }); } catch { } };
  return { send, js, w, bild, zu, fehler };
}
export function png(buf) {
  let p = 8, b, h, typ, teile = []; while (p < buf.length) { const l = buf.readUInt32BE(p), t = buf.toString('latin1', p + 4, p + 8), d = buf.subarray(p + 8, p + 8 + l); if (t === 'IHDR') { b = d.readUInt32BE(0); h = d.readUInt32BE(4); typ = d[9]; } if (t === 'IDAT') teile.push(d); p += 12 + l; }
  const k = typ === 6 ? 4 : 3, r = inflateSync(Buffer.concat(teile)), z = b * k, o = Buffer.alloc(z * h);
  for (let y = 0; y < h; y++) { const f = r[y * (z + 1)], q = y * (z + 1) + 1; for (let x = 0; x < z; x++) { const a = x >= k ? o[y * z + x - k] : 0, u = y ? o[(y - 1) * z + x] : 0, c = x >= k && y ? o[(y - 1) * z + x - k] : 0; let v = r[q + x]; if (f === 1) v += a; else if (f === 2) v += u; else if (f === 3) v += (a + u) >> 1; else if (f === 4) { const e = a + u - c, pa = Math.abs(e - a), pb = Math.abs(e - u), pc = Math.abs(e - c); v += pa <= pb && pa <= pc ? a : pb <= pc ? u : c; } o[y * z + x] = v; } }
  return { b, h, px: (x, y) => { const i = y * z + x * k; return [o[i], o[i + 1], o[i + 2]]; } };
}
export const lum = c => { const v = c.map(x => { x /= 255; return x <= .03928 ? x / 12.92 : ((x + .055) / 1.055) ** 2.4; }); return .2126 * v[0] + .7152 * v[1] + .0722 * v[2]; };
export const kontrast = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + .05) / (Math.min(x, y) + .05); };
