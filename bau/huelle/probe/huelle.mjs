// Die echte Seite in Chrome, dahinter die echte Hülle mit dem echten Kern (probe/Sources, läuft in Ubuntu).
// Chrome spielt WebKit: Jede neue Webansicht ist hier ein neuer Tab.
import { spawn, execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { createInterface } from 'node:readline';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { starteChrome } from '../../seite/probe/app.mjs';

export const hier = dirname(fileURLToPath(import.meta.url));
export const warte = ms => new Promise(r => setTimeout(r, ms));
/** Nie ohne Ende warten: Sonst sagt ein hängender Fall nichts. */
const hoechstens = (sekunden, was, p) => { let t; return Promise.race([p, new Promise((_, nein) => { t = setTimeout(() => nein(Error(`Dauerte über ${sekunden} s: ${was}`)), sekunden * 1000); })]).finally(() => clearTimeout(t)); };
const UBUNTU = process.env.UBUNTU || 'Ubuntu-24.04';
const PROGRAMM = process.env.PROBE || '/root/huelle-bau/.build-1/out/Products/Debug-linux-x86_64/huellenprobe';
const DREHBUCH = readFileSync(join(hier, '..', 'd2', 'App', 'Drehbuch.js'), 'utf8');
const wsl = (...a) => ['-d', UBUNTU, '--', ...a];
const umgebung = { ...process.env, MSYS_NO_PATHCONV: '1' };
export const inUbuntu = (...a) => execFileSync('wsl.exe', wsl(...a), { env: umgebung, encoding: 'utf8' });

const VORAB = `window.webkit = { messageHandlers: { kern: { postMessage: t => zurHuelle(t) } } };
window.fehler = []; addEventListener("error", e => fehler.push(String(e.error?.stack || e.message))); addEventListener("unhandledrejection", e => fehler.push(String(e.reason?.stack || e.reason)));`;

// flaeche: Breite und Höhe. schrift: so groß wie am iPhone eingestellt, 17 ist normal. schriftart: statt der Schrift dieses Rechners
export async function oeffne({ inhalt = '4', chrome, ordner, starte = true, flaeche = [393, 852], schrift, schriftart } = {}) {
  ordner ??= inUbuntu('mktemp', '-d', '/tmp/huelle-XXXXXX').trim();
  const app = { ordner, chrome, seiten: 0, ereignisse: [], her: [], fehler: [], tot: false, seite: null, haengt: false, notseite: false };
  let prozess, offeneFragen = [];
  const sage = b => { if (!app.tot) prozess.stdin.write(JSON.stringify(b) + '\n'); };
  app.sage = async (tu, mehr = {}) => { sage({ tu, ...mehr }); await warte(20); };
  app.wie = () => hoechstens(20, 'Antwort der Hülle', new Promise(r => { offeneFragen.push(r); sage({ tu: 'wie' }); }));
  app.endet = () => hoechstens(20, 'Ende der App', app.ende);

  // ---------- Ein Tab ist eine Webansicht ----------
  const baueSeite = async nummer => {
    app.seiten++;
    app.notseite = false;
    await wirfWeg();
    const ziel = await (await fetch(`http://127.0.0.1:${chrome.port}/json/new?about:blank`, { method: 'PUT' })).json();
    const ws = new WebSocket(ziel.webSocketDebuggerUrl);
    await hoechstens(20, 'Verbindung zum Tab', new Promise(r => { ws.onopen = r; }));
    let n = 0;
    const offen = {};
    const send = (method, params = {}) => hoechstens(20, method, new Promise((r, nein) => { if (s.tot) return nein(Error('Seite ist weg')); const id = ++n; offen[id] = r; absagen.add(nein); ws.send(JSON.stringify({ id, method, params })); }));
    // Wer noch auf eine Antwort dieser Seite wartet, erfährt, dass sie weg ist. Sonst wartet er für immer
    const absagen = new Set();
    const s = { nummer, ziel, ws, send, tot: false, sageAb: () => absagen.forEach(nein => nein(Error('Seite ist weg'))) };
    ws.onmessage = e => {
      const m = JSON.parse(e.data);
      if (m.id) return offen[m.id]?.(m);
      if (m.method === 'Runtime.bindingCalled' && !s.tot) sage({ tu: 'seite', nummer, text: m.params.payload });
      if (m.method === 'Runtime.exceptionThrown') app.fehler.push(m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text);
    };
    s.js = async (t, warteAuf = true) => { const r = await send('Runtime.evaluate', { expression: t, awaitPromise: warteAuf, returnByValue: true, replMode: true }); if (r.result?.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description || 'JS'); return r.result?.result.value; };
    app.seite = s;
    await send('Runtime.enable'); await send('Page.enable'); await send('Runtime.addBinding', { name: 'zurHuelle' });
    await send('Page.bringToFront');
    await send('Emulation.setFocusEmulationEnabled', { enabled: true });
    await send('Emulation.setDeviceMetricsOverride', { width: flaeche[0], height: flaeche[1], deviceScaleFactor: 1, mobile: false });
    await send('Page.addScriptToEvaluateOnNewDocument', { source: VORAB });
    if (schrift || schriftart) await send('Page.addScriptToEvaluateOnNewDocument', { source: `new MutationObserver((_, o) => { const h = document.documentElement; if (!h) return; o.disconnect(); h.style.fontSize = "${schrift ?? 17}px"; const s = h.appendChild(document.createElement("style")); s.textContent = ${JSON.stringify(schriftart ? `.telefon{--schrift:${schriftart} !important}` : '')}; }).observe(document, { childList: true })` });
    if (!app.laedtNicht) await send('Page.navigate', { url: chrome.seite });
  };
  const wirfWeg = async () => {
    const s = app.seite;
    app.seite = null;
    if (!s) return;
    s.tot = true;
    s.sageAb();
    s.ws.close();
    await fetch(`http://127.0.0.1:${chrome.port}/json/close/${s.ziel.id}`).catch(() => {});
  };
  app.wirfTabWeg = async melde => { const nummer = app.seite.nummer; await wirfWeg(); if (melde) await app.sage('abgestuerzt', { nummer }); };

  // ---------- Was die Hülle will, der Reihe nach ----------
  let reihe = Promise.resolve();
  const nimm = async m => {
    if (m.wie) return offeneFragen.shift()?.(m);
    if (m.baue) return baueSeite(m.baue);
    if (m.uebergib) {
      const s = app.seite;
      if (!s || s.nummer !== m.nummer) return;
      app.her.push(JSON.parse(m.uebergib));
      if (app.haengt) return;
      // Wie callAsyncJavaScript: Der Stand ist eine Angabe, kein Programm
      s.js(`vomKern(${JSON.stringify(m.uebergib)})`).then(() => sage({ tu: 'uebergeben', kennung: m.kennung }), e => sage({ tu: 'uebergeben', kennung: m.kennung, wie: String(e).slice(0, 80) }));
      return;
    }
    if (m.notseite) { app.notseite = true; return wirfWeg(); }
    if (m.bereit) return;
    app.ereignisse.push(m);
  };
  const starteProgramm = async mit => {
    app.tot = false;
    // HOME: Die Merker des Prüfbaus (UserDefaults) gehören zu diesem Ordner. Sonst nähme ein zweiter Lauf daneben sie weg
    prozess = spawn('wsl.exe', wsl('env', 'TZ=Europe/Zurich', `HOME=${ordner}`, PROGRAMM, ordner, mit), { env: umgebung, stdio: ['pipe', 'pipe', 'inherit'] });
    prozess.stdin.on('error', () => {});
    app.ende = new Promise(r => prozess.on('exit', () => { app.tot = true; r(); }));
    const da = new Promise(r => { app.istDa = r; });
    createInterface({ input: prozess.stdout }).on('line', z => {
      const m = JSON.parse(z);
      if (m.bereit) app.istDa();
      // „wie“ und Übergaben dürfen nicht auf das Bauen eines Tabs warten, die Reihenfolge untereinander bleibt
      reihe = reihe.then(() => nimm(m)).catch(e => app.fehler.push(String(e)));
    });
    await hoechstens(30, 'Start der Hülle', da);
    if (starte) await app.sage('starte');
  };
  /** App ist weg (oder wird beendet) und startet neu, mit dem, was auf der Platte liegt. */
  app.neustart = async () => {
    if (!app.tot) { prozess.kill(); inUbuntu('bash', '-c', `pkill -9 -f '[h]uellenprobe ${ordner}' || true`); }
    await app.endet();
    await hoechstens(20, 'Reihe', reihe);
    await wirfWeg();
    app.gesichert = app.sicherung();
    app.her.length = 0;
    offeneFragen = [];
    await starteProgramm('voll');
  };

  /** Schalter für den nächsten App-Start. Erst wenn die App geantwortet hat, ist er festgehalten und sie darf enden. */
  app.beimStart = async was => { await app.sage('beimStart', was); await app.wie(); };

  // ---------- Tippen ----------
  app.schritt = async (art, tu, w, sekunden = 15, mehr = {}) => {
    const was = JSON.stringify({ art, tu, w, ...mehr });
    let a = 'keine Seite';
    for (const bis = Date.now() + sekunden * 1000; Date.now() < bis; await warte(60)) {
      const s = app.seite;
      if (!s || !await s.js('typeof S === "object" && !!S && typeof vomKern === "function"').catch(() => false)) continue;
      a = await s.js(`(function (was) { ${DREHBUCH} })(${JSON.stringify(was)})`).catch(e => String(e));
      if (!a.startsWith('noch nicht')) return a;
    }
    throw Error(`Ging nicht: ${art} ${tu ?? ''} ${w ?? ''} (${a}) | ${await app.zeige().then(z => `Blatt ${z.blatt}, Frage ${z.frage}`).catch(() => 'keine Seite')}`);
  };
  app.k = async (tu, w) => { const a = await app.schritt('tippe', tu, w); if (a) throw Error(a); };
  app.tipp = async t => { for (const z of t) await app.k('taste', z); };
  app.sieht = (w, sekunden) => app.schritt('text', null, w, sekunden);
  app.zeige = async () => JSON.parse(await app.schritt('zeige'));
  app.text = async () => (await app.zeige()).text;
  app.bis = async (was, f, sekunden = 15) => { for (const bis = Date.now() + sekunden * 1000; Date.now() < bis; await warte(60)) if (await f()) return; throw Error('Kam nie: ' + was + ' | ' + JSON.stringify(await app.wie())); };
  app.steht = (sekunden = 15) => app.bis('Seite steht', async () => !app.tot && (await app.wie()).wie === 'steht' && await app.seite?.js('BEREIT').catch(() => false), sekunden);
  app.lies = name => inUbuntu('cat', ordner + '/' + name);
  app.sicherung = () => { try { return JSON.parse(inUbuntu('cat', ordner + '/sicherung.json')).inhalt; } catch { return null; } };
  app.protokoll = () => JSON.parse(inUbuntu('cat', ordner + '/protokoll.json'));
  app.dosis = async (kh = '45', d = '4') => { await app.k('eintragen'); await app.tipp(kh); await app.k('feld', 'dosis'); await app.tipp(d); };
  app.zu = async () => { if (!app.tot) prozess.stdin.end(); await app.endet(); await hoechstens(20, 'Reihe', reihe); await wirfWeg(); inUbuntu('rm', '-rf', ordner); };
  await starteProgramm(inhalt);
  if (starte) await app.steht(20);
  return app;
}

export async function gruppe(name, faelle) {
  const nur = process.argv[2];
  const chrome = await starteChrome();
  let gut = 0, rot = 0;
  for (const [titel, tu] of Object.entries(faelle)) {
    if (nur && !titel.toLowerCase().includes(nur.toLowerCase())) continue;
    let app;
    const offen = [];
    const p = (was, stimmt, zeige) => { if (stimmt) gut++; else { rot++; offen.push(`   rot: ${was}${zeige === undefined ? '' : ' | ' + JSON.stringify(zeige).slice(0, 900)}`); } };
    const beginn = Date.now();
    try {
      await tu({ p, oeffne: async (mehr = {}) => (app = await oeffne({ chrome, ...mehr })) });
      p('Seite ohne eigenen Fehler', !app.fehler.length && !(await app.seite?.js('fehler').catch(() => []))?.length, app.fehler);
      if (!app.tot) {
        const w = await app.wie();
        p('Loop rechnete nie vor der Dosis', w.vorDerDosis === 0);
        p('kein Auftrag abgelehnt, den die Seite hätte sperren müssen', !w.zeilen.some(z => /abgelehnt: (feld|grenze|unbekannt|nur_kern|falsche_phase|reihenfolge)/.test(z)), w.zeilen);
      }
    } catch (e) { p('lief durch', false, String(e)); }
    try { await app?.zu(); } catch { /* war schon zu */ }
    console.log(`${offen.length ? 'ROT ' : 'gut '} ${titel} (${((Date.now() - beginn) / 1000).toFixed(1)} s)`);
    offen.forEach(z => console.log(z));
  }
  await chrome.zu();
  console.log(`${name}: ${gut} gut, ${rot} rot`);
  process.exit(rot ? 1 : 0);
}
