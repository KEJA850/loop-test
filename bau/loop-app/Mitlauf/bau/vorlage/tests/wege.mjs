// eigener Chrome ohne Fenster, gesteuert über CDP
import { verbinde } from './beweise/verbinde.mjs'; import { spawn } from 'node:child_process'; import { readFileSync, writeFileSync } from 'node:fs';
const [,, seite, ordner] = process.argv; if (!ordner) { console.error('Bitte über alle.mjs starten, der Ordner fehlt.'); process.exit(2); }
const c = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost','--disable-gpu','--disable-background-networking','--disable-component-update','--no-first-run','--disable-sync','--remote-debugging-port=0',`--user-data-dir=${ordner}/profil-pruef3`,'--window-size=1100,1000','about:blank'], { stdio: ['ignore','ignore','pipe'] });
const ws0 = await new Promise(r => { let t=''; c.stderr.on('data', d => { t+=d; const m=t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
const port = new URL(ws0).port; const ziel = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type==='page');
const ws = await verbinde(ziel.webSocketDebuggerUrl);
let n=0; const offen={}, fehler=[]; ws.onmessage = e => { const m=JSON.parse(e.data); if (m.id) { offen[m.id](m); } else if (m.method==='Runtime.exceptionThrown') fehler.push(m.params.exceptionDetails.exception?.description); };
const send=(method,params={})=>new Promise(r=>{const id=++n;offen[id]=r;ws.send(JSON.stringify({id,method,params}))});
const js=async t=>{const r=await send('Runtime.evaluate',{expression:t,awaitPromise:true,returnByValue:true,replMode:true}); if(r.result.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description||'JS'); return r.result.result.value};
const w=ms=>new Promise(r=>setTimeout(r,ms));
const geladen=async()=>{for(let i=0;i<200&&!await js('document.readyState==="complete"&&typeof zeichne==="function"&&!!T?.children.length').catch(()=>false);i++)await w(50)};      // auf einem vollen Rechner reichen 900 ms nicht
await send('Runtime.enable'); await send('Page.enable'); await send('DOM.enable'); await send('Page.navigate',{url:seite+(process.env.ABSTAND ? '#abstand=' + process.env.ABSTAND : '')}); await w(900); await geladen();
const aus={}; await js('if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0'); if (process.env.AUFNAHME) await js(readFileSync(process.env.AUFNAHME_JS, "utf8")); aus.wege=await js(readFileSync(ordner+"/wege.js","utf8").trim()); if (process.env.AUFNAHME) writeFileSync(process.env.AUFNAHME, JSON.stringify(await js("AUFNAHME.hol()")));
aus.fehler=fehler; console.log(JSON.stringify(aus,null,1)); ws.close(); c.kill();
