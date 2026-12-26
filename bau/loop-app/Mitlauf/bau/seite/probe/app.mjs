// Die echte App-Seite in einem Chrome ohne Fenster, dahinter statt der App der Ersatzkern.
// const app = await oeffneApp({ lage: 'normal' }); await app.k('eintragen'); …; await app.zu()
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync, readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { createInterface } from 'node:readline';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const hier = dirname(fileURLToPath(import.meta.url));
// Ein anderer Ordner mit index.html, seite.css, seite.js: für absichtliche Fehler
const APP = resolve(process.env.APP_SEITE || join(hier, '..', 'app'));
// Ein anderer Kern mit demselben Aufruf, später der aus Swift
const KERN = process.env.KERN ? JSON.parse(process.env.KERN) : ['python', '-B', '-X', 'utf8', join(hier, 'kern_ersatz.py')];
const warte = ms => new Promise(r => setTimeout(r, ms));

export function kern() {
  const p = spawn(KERN[0], KERN.slice(1), { stdio: ['pipe', 'pipe', 'inherit'] });
  const offen = [];
  createInterface({ input: p.stdout }).on('line', z => {
    let antwort;
    // Startet Ubuntu nicht, schickt Windows statt des Kerns eine eigene Meldung, mit einem Nullzeichen hinter jedem Buchstaben
    try { antwort = JSON.parse(z); } catch { antwort = { fehler: 'keine Antwort vom Kern, sondern: ' + z.replaceAll('\0', '').trim().slice(0, 300) }; }
    offen.shift()?.(antwort);
  });
  return { frag: b => new Promise(r => { offen.push(r); p.stdin.write(JSON.stringify(b) + '\n'); }), zu: () => p.stdin.end() };
}

// Vor jedem Programm der Seite: die Uhr, die der Test stellt, und der Weg zum Kern
const VORAB = `(() => {
  const echt = Date.now.bind(Date), g = JSON.parse(sessionStorage.probe || "{}");
  window.probe = { uhr: g.uhr ?? 0, laeuft: g.laeuft ?? false, seit: echt(), fehler: [] };
  Date.now = () => probe.uhr + (probe.laeuft ? echt() - probe.seit : 0);
  window.webkit = { messageHandlers: { kern: { postMessage: t => zumErsatz(t) } } };
  addEventListener("error", e => probe.fehler.push(String(e.error?.stack || e.message)));
  addEventListener("unhandledrejection", e => probe.fehler.push(String(e.reason?.stack || e.reason)));
})();`;

export async function starteChrome() {
  const ordner = mkdtempSync(join(tmpdir(), 'app-'));
  const chrome = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1', '--disable-background-networking', '--disable-component-update', '--disable-gpu', '--no-first-run', '--disable-background-timer-throttling', '--disable-renderer-backgrounding', '--disable-backgrounding-occluded-windows', '--remote-debugging-port=0', `--user-data-dir=${ordner}/p`, '--window-size=500,1000', 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] });
  const adresse = await new Promise(r => { let t = ''; chrome.stderr.on('data', d => { t += d; const m = t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
  // Wie im App-Paket: eine Adresse für alles, sonst nichts
  const netz = [];
  const server = createServer((q, a) => {
    const name = q.url.slice(1);
    netz.push(name);
    const art = { 'index.html': 'text/html', 'seite.css': 'text/css', 'seite.js': 'text/javascript' }[name];
    if (!art) { a.writeHead(404); a.end(); return; }
    a.writeHead(200, { 'content-type': art + '; charset=utf-8', 'cache-control': 'no-store' });
    a.end(readFileSync(join(APP, name)));
  });
  await new Promise(r => server.listen(0, '127.0.0.1', r));
  return {
    port: new URL(adresse).port, seite: `http://127.0.0.1:${server.address().port}/index.html`, netz,
    zu: async () => { chrome.kill(); server.close(); await warte(300); try { rmSync(ordner, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch { /* Chrome hält manchmal noch eine Datei fest */ } }
  };
}

// Auch auf eine Anfrage antwortet Chrome ganz selten nicht. Nach 15 Sekunden noch einmal, nach dem dritten Mal ist der Fall rot
async function hole(adresse, wie) {
  for (let versuch = 1; ; versuch++) {
    try { return await fetch(adresse, { ...wie, signal: AbortSignal.timeout(15000) }); } catch (e) { if (versuch === 3) throw Error('Chrome antwortet nicht: ' + e.message); }
  }
}
// Selten scheitert die Verbindung zu Chrome. Wer nur auf „offen“ wartet, wartet dann für immer
async function verbinde(adresse) {
  for (let versuch = 0; versuch < 5; versuch++) {
    const ws = new WebSocket(adresse);
    const offen = await new Promise(r => {
      const wecker = setTimeout(() => r(false), 10000);
      ws.onopen = () => { clearTimeout(wecker); r(true); };
      ws.onerror = ws.onclose = () => { clearTimeout(wecker); r(false); };
    });
    if (offen) return ws;
    try { ws.close(); } catch { /* war nie offen */ }
    await warte(300);
  }
  throw Error('Chrome nimmt keine Verbindung an');
}

export async function oeffneApp({ lage, chrome, uhr, ...mehr } = {}) {
  const eigener = !chrome;
  chrome ??= await starteChrome();
  const K = kern();
  const start = await K.frag({ tu: 'neu', lage, ...mehr });
  if (start.fehler) throw Error('Kern: ' + start.fehler);
  const ziel = await (await hole(`http://127.0.0.1:${chrome.port}/json/new?about:blank`, { method: 'PUT' })).json();
  const ws = await verbinde(ziel.webSocketDebuggerUrl);
  let n = 0;
  const offen = {}, wecken = new Set();
  // Ganz selten antwortet Chrome auf einen Befehl gar nicht. Dann sagt der Test, worauf er gewartet hat, statt für immer zu hängen
  const send = (method, params = {}, grenze = 60000) => new Promise((gut, schlecht) => {
    const id = ++n;
    const wecker = setTimeout(() => { delete offen[id]; wecken.delete(wecker); schlecht(Error(`Chrome antwortet nicht auf ${method}`)); }, grenze);
    wecken.add(wecker);
    offen[id] = m => { clearTimeout(wecker); wecken.delete(wecker); gut(m); };
    ws.send(JSON.stringify({ id, method, params }));
  });
  const app = {
    K, konsole: [], hin: [], her: [], stoerung: null, stau: [], bilder: [], chrome,
    jetzt: uhr ?? Date.parse(JSON.parse(readFileSync(join(hier, '..', '..', 'beispiele', 'lage', `${lage || 'normal'}.json`), 'utf8')).umgebung.jetzt)
  };
  // Alles nacheinander, wie im Kern
  let reihe = Promise.resolve();
  const inReihe = f => { const p = reihe.then(f); reihe = p.catch(() => {}); return p; };
  const js = async t => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: true, returnByValue: true, replMode: true }); if (r.result?.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description || 'JS'); return r.result?.result.value; };
  const zurSeite = async texte => {
    for (const text of texte) {
      app.her.push(JSON.parse(text));
      if (app.stoerung?.her && await app.stoerung.her(text, app) === false) continue;
      await js(`vomKern(${JSON.stringify(text)})`);
    }
  };
  app.zurSeite = zurSeite;
  const befehl = async b => { const a = await K.frag(b); if (a.fehler) throw Error(`Kern bei ${b.tu}: ${a.fehler}`); await zurSeite(a.an_seite); return a; };
  ws.onmessage = e => {
    const m = JSON.parse(e.data);
    if (m.id) { offen[m.id]?.(m); return; }
    if (m.method === 'Runtime.bindingCalled') {
      const text = m.params.payload, a = JSON.parse(text);
      app.hin.push(a);
      inReihe(async () => { if (app.stoerung?.hin && await app.stoerung.hin(a, text, app) === false) return; await befehl({ tu: 'empfange', text }); });
    } else if (m.method === 'Runtime.exceptionThrown') app.konsole.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text);
    else if (m.method === 'Runtime.consoleAPICalled' && ['error', 'warning'].includes(m.params.type)) app.konsole.push(m.params.args.map(a => a.value || a.description).join(' '));
  };
  await send('Runtime.enable'); await send('Page.enable'); await send('Runtime.addBinding', { name: 'zumErsatz' });
  await send('Page.bringToFront');
  await send('Emulation.setFocusEmulationEnabled', { enabled: true });
  await send('Emulation.setDeviceMetricsOverride', { width: 393, height: 852, deviceScaleFactor: 1, mobile: false });
  await send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'light' }] });      // sonst gilt, was dieser PC gerade eingestellt hat
  await send('Page.addScriptToEvaluateOnNewDocument', { source: VORAB.replace('g.uhr ?? 0', () => 'g.uhr ?? ' + app.jetzt) });

  app.js = js; app.send = send; app.warte = warte;
  // Alles ausgerichtet, was unterwegs ist
  app.ruhe = async () => { for (let i = 0; i < 3; i++) { await js('await new Promise(r => requestAnimationFrame(() => setTimeout(r, 0)))'); let r; do { r = reihe; await r; } while (r !== reihe); } };
  app.befehl = async b => { const a = await inReihe(() => befehl(b)); await app.ruhe(); return a; };
  app.kernNur = b => inReihe(() => K.frag(b));      // ohne dass die Seite etwas davon hört
  const geh = () => send('Page.navigate', { url: chrome.seite }, 10000);
  app.lade = async () => { await geh().catch(geh); for (let i = 0; i < 100 && !await js('typeof vomKern === "function" && document.readyState === "complete"').catch(() => false); i++) await warte(20); await warte(20); await app.ruhe(); };
  // Die Uhr von Seite und Kern zugleich
  app.stelleUhr = async ms => { app.jetzt = ms; await app.kernNur({ tu: 'zeit', ms }); await js(`probe.uhr=${ms};probe.seit=performance.timeOrigin+performance.now()`); await js(`sessionStorage.probe=JSON.stringify({uhr:${ms}})`); };
  // Sonst steht die Uhr, damit jede Zeit im Test genau bekannt ist. Zeitgeber, die auf die Uhr schauen, brauchen eine laufende
  app.uhrLaeuft = () => js('probe.uhr=Date.now();probe.seit=performance.timeOrigin+performance.now();probe.laeuft=true');
  app.minuten = async (m, still) => { await app.stelleUhr(app.jetzt + m * 60000); if (!still) await app.befehl({ tu: 'minute' }); };
  // Gibt es ihn zweimal, zählt der vordere. Der dahinter ist gesperrt
  const finde = (tu, w) => `(l=>l.find(e=>!e.closest('[inert]'))??l[0])([...T.querySelectorAll('[data-tu="${tu}"]')].filter(e=>${w === undefined ? 'true' : `e.dataset.w===${JSON.stringify(String(w))}`}))`;
  app.da = (tu, w) => js(`(b=>!!b&&!b.disabled&&!b.closest('[inert]'))(${finde(tu, w)})`);
  // Ein Tipp wie von Hand. Fehlt der Knopf oder ist er gesperrt, stimmt der Weg nicht
  app.k = async (tu, w) => {
    const f = await js(`(()=>{sperrBis=0;const b=${finde(tu, w)};if(!b)return "fehlt";if(b.disabled||b.closest("[inert]"))return "gesperrt";b.click();return ""})()`);
    if (f) throw Error(`Knopf ${f}: ${tu} ${w ?? ''} | ${await app.text()}`);
    await app.ruhe();
  };
  app.tipp = async s => { for (const c of s) await app.k('taste', c); };
  app.schreib = async (feld, text) => { await js(`(()=>{const e=T.querySelector('[data-eingabe="${feld}"]');e.focus();e.value=${JSON.stringify(text)};e.dispatchEvent(new Event("input",{bubbles:true}))})()`); await app.ruhe(); };
  app.text = () => js('T.innerText.replace(/\\s+/g," ").trim()');
  app.frage = () => js('T.querySelector(".frage")?.innerText.replace(/\\s+/g," ").trim()??""');
  app.blatt = () => js('T.querySelector(".blatt")?.innerText.replace(/\\s+/g," ").trim()??""');
  app.S = () => js('JSON.parse(JSON.stringify(S))');
  app.platte = async () => { const a = await app.kernNur({ tu: 'platte' }); return a; };
  app.letzter = name => app.hin.findLast(a => !name || a.auftrag === name);
  app.zu = async () => { wecken.forEach(clearTimeout); ws.close(); K.zu(); if (eigener) await chrome.zu(); else await hole(`http://127.0.0.1:${chrome.port}/json/close/${ziel.id}`).catch(() => {}); };
  await app.lade();
  return app;
}
