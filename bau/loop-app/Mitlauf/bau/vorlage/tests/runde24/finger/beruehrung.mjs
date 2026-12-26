// Ein Chrome mit echten Berührungen (Input.dispatchTouchEvent). await mitFinger(async ({ js, runter, hoch, mitte }) => { … })
import { spawn } from 'node:child_process'; import { mkdtempSync, rmSync, readFileSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, resolve } from 'node:path'; import { pathToFileURL } from 'node:url';
import { hier as B, standard } from '../../beweise/chrome.mjs'; import { verbinde } from '../../beweise/verbinde.mjs';
export async function mitFinger(tu, datei = process.argv[2] ? resolve(process.argv[2]) : standard) {
  const o = mkdtempSync(join(tmpdir(), 'finger-'));
  const c = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost', '--disable-background-networking', '--disable-component-update', '--disable-gpu', '--overscroll-history-navigation=0', '--no-first-run', '--remote-debugging-port=0', `--user-data-dir=${o}/p`, '--window-size=1100,1000', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  try {
    const ws0 = await new Promise(r => { let t = ''; c.stderr.on('data', d => { t += d; const m = t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
    const ziel = (await (await fetch(`http://127.0.0.1:${new URL(ws0).port}/json`)).json()).find(x => x.type === 'page'), ws = await verbinde(ziel.webSocketDebuggerUrl);
    let n = 0; const offen = {}, konsole = [];
    ws.onmessage = e => { const m = JSON.parse(e.data); if (m.id) offen[m.id]?.(m); else if (m.method === 'Runtime.exceptionThrown') konsole.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text); };
    const send = (method, params = {}) => new Promise((r, x) => { const id = ++n; offen[id] = m => m.error ? x(Error(method + ': ' + m.error.message)) : r(m); ws.send(JSON.stringify({ id, method, params })); });
    const js = async t => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: true, returnByValue: true, replMode: true }); if (r.result?.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description || 'JS'); return r.result.result.value; };
    await send('Runtime.enable'); await send('Page.enable'); await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 }); await send('Emulation.setFocusEmulationEnabled', { enabled: true });
    await send('Page.navigate', { url: pathToFileURL(datei).href + (process.env.ABSTAND ? '#abstand=' + process.env.ABSTAND : '') });
    for (let i = 0; i < 200 && !await js('document.readyState === "complete" && typeof zeichne === "function" && !!T?.children.length').catch(() => false); i++) await new Promise(r => setTimeout(r, 50));
    await js('if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0;' + readFileSync(join(B, 'helfer.js'), 'utf8'));
    // In der App füllt die Seite den Bildschirm. Hier würde sonst die PC-Seite mitrollen oder zurückblättern, wenn ein Finger zieht
    await js('document.documentElement.style.overflow=document.body.style.overflow="hidden"'); await send('Page.resetNavigationHistory');
    const mitte = (tu, w) => js(`(()=>{const b=[...T.querySelectorAll('[data-tu="${tu}"]')].find(b=>${w === undefined ? 'true' : `b.dataset.w===${JSON.stringify(w)}`}&&b.getClientRects().length);if(!b)return null;const r=b.getBoundingClientRect();return {x:r.left+r.width/2,y:r.top+r.height/2}})()`);
    const runter = p => send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [p] }), hoch = () => send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    await tu({ js, send, runter, hoch, mitte });
    ws.close(); return konsole;
  } finally { c.kill(); await new Promise(r => setTimeout(r, 300)); try { rmSync(o, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} }
}
