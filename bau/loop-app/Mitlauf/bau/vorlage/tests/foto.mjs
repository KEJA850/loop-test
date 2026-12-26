// eigener Chrome ohne Fenster, gesteuert über CDP
import { verbinde } from './beweise/verbinde.mjs'; import { spawn } from 'node:child_process'; import { readFileSync, writeFileSync } from 'node:fs';
const [,, seite, ordner] = process.argv; if (!ordner) { console.error('Bitte über alle.mjs starten, der Ordner fehlt.'); process.exit(2); }
const c = spawn(process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe', [...(process.env.CHROME_ARGS || '').split(' ').filter(Boolean), '--headless=new', '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1, EXCLUDE localhost','--disable-gpu','--disable-background-networking','--disable-component-update','--no-first-run','--disable-sync','--remote-debugging-port=0',`--user-data-dir=${ordner}/profil-pruef`,'--window-size=1100,1000','about:blank'], { stdio: ['ignore','ignore','pipe'] });
const ws0 = await new Promise(r => { let t=''; c.stderr.on('data', d => { t+=d; const m=t.match(/ws:\/\/\S+/); if (m) r(m[0]); }); });
const port = new URL(ws0).port; const ziel = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x => x.type==='page');
const ws = await verbinde(ziel.webSocketDebuggerUrl);
let n=0; const offen={}, fehler=[]; ws.onmessage = e => { const m=JSON.parse(e.data); if (m.id) { offen[m.id](m); } else if (m.method==='Runtime.exceptionThrown') fehler.push(m.params.exceptionDetails.exception?.description); };
const send=(method,params={})=>new Promise(r=>{const id=++n;offen[id]=r;ws.send(JSON.stringify({id,method,params}))});
const js=async t=>{const r=await send('Runtime.evaluate',{expression:t,awaitPromise:true,returnByValue:true,replMode:true}); if(r.result.exceptionDetails) throw Error(r.result.exceptionDetails.exception?.description||'JS'); return r.result.result.value};
const w=ms=>new Promise(r=>setTimeout(r,ms));
const geladen=async()=>{for(let i=0;i<200&&!await js('document.readyState==="complete"&&typeof zeichne==="function"&&!!T?.children.length').catch(()=>false);i++)await w(50)};      // auf einem vollen Rechner reichen 900 ms nicht
process.on('exit',()=>c.kill());      // auch wenn die Prüfung abbricht
await send('Runtime.enable'); await send('Page.enable'); await send('DOM.enable'); await send('Page.navigate',{url:seite+(process.env.ABSTAND ? '#abstand=' + process.env.ABSTAND : '')}); await w(900); await geladen(); await js('if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0');
// Testbilder erzeugen
const bild=async(name,typ,b,h,farbe)=>{const d=await js(`(()=>{const c=document.createElement('canvas');c.width=${b};c.height=${h};const x=c.getContext('2d');x.fillStyle='${farbe}';x.fillRect(0,0,${b},${h});return c.toDataURL('${typ}').split(',')[1]})()`);writeFileSync(`${ordner}/${name}`,Buffer.from(d,'base64'));};
await bild('weiss.png','image/png',4032,3024,'#fff'); await bild('schwarz.jpg','image/jpeg',3024,4032,'#000'); writeFileSync(`${ordner}/kaputt.heic`,'kein bild');
const waehle=async f=>{const {result:{root}}=await send('DOM.getDocument');const {result:{nodeId}}=await send('DOM.querySelector',{nodeId:root.nodeId,selector:'#galerie'});await send('DOM.setFileInputFiles',{nodeId,files:[process.platform==='win32'?`${ordner}/${f}`.replaceAll('/','\\'):`${ordner}/${f}`]});await w(700)};
const aus={};
await js(`S=start({ansicht:'einstellungen'});zeichne();sperrBis=0;T.querySelector('[data-tu=aussehen]').click()`);
aus.vorher=await js(`({knopf:!!T.querySelector('[data-tu=bildwahl]'),weg:!!T.querySelector('[data-tu=bildweg]')})`);
await waehle('kaputt.heic'); aus.kaputt=await js(`({text:T.querySelector('.fertig,.meldezeile')?.innerText,bild:A.bild})`);
const messen=`(()=>{const lum=c=>{const v=c.map(x=>{x/=255;return x<=.03928?x/12.92:((x+.055)/1.055)**2.4});return .2126*v[0]+.7152*v[1]+.0722*v[2]};
 const cv=document.createElement('canvas').getContext('2d',{willReadFrequently:true});const rgb=s=>{cv.clearRect(0,0,1,1);cv.fillStyle='#000';cv.fillStyle=s;cv.fillRect(0,0,1,1);const d=cv.getImageData(0,0,1,1).data;return[d[0],d[1],d[2],d[3]/255]};
 const erg={};for(const d of Object.keys(DESIGNS))for(const m of ['hell','dunkel']){A.design=d;A.modus=m;anziehen();let min=99,wo='';document.querySelectorAll('#klein .telefon > .inhalt *').forEach(e=>{if(e.closest('svg')||![...e.childNodes].some(x=>x.nodeType===3&&x.data.trim())||e.closest(':disabled'))return;let schicht=[],p=e;for(;p&&!p.classList.contains('telefon');p=p.parentElement){const c=rgb(getComputedStyle(p).backgroundColor);if(c[3]>0)schicht.push(c);if(c[3]>.995)break}let g=FOTO.map(x=>m==='dunkel'?x*.65:x);for(const c of schicht.reverse())g=g.map((x,i)=>c[i]*c[3]+x*(1-c[3]));const a=lum(rgb(getComputedStyle(e).color).slice(0,3)),b=lum(g),q=(Math.max(a,b)+.05)/(Math.min(a,b)+.05);if(q<min){min=q;wo=e.innerText.slice(0,25)}});erg[d+' '+m]=min.toFixed(2)+' '+wo}return erg})()`;
for (const [f,foto] of [['weiss.png','[255,255,255]'],['schwarz.jpg','[0,0,0]']]) { await waehle(f); aus[f]=await js(`(()=>{const i=new Image();i.src=A.bild;return i.decode().then(()=>({b:i.width,h:i.height,kb:Math.round(A.bild.length/1024),klasse:T.className}))})()`); await js(`globalThis.FOTO=${foto}`); aus[f].kontrast=await js(messen); }
await js(`A.design='zitrone';A.modus='dunkel';anziehen()`); await send('Page.reload'); await w(900); await geladen(); await js('if (typeof RECHENZEIT !== "undefined") RECHENZEIT = 0');
aus.nachNeustart=await js(`({klasse:T.className,bild:!!A.bild})`);
await js(`S=start({ansicht:'einstellungen'});zeichne();sperrBis=0;T.querySelector('[data-tu=aussehen]').click();sperrBis=0;T.querySelector('[data-tu=bildweg]').click()`); aus.entfernt=await js(`({klasse:T.className,blatt:S.blatt,var:getComputedStyle(document.documentElement).getPropertyValue('--bild')})`);
// Kernweg mit Foto
await js(`zeigeBild(BEISPIELE[0]);S=start();zeichne()`);
aus.weg=await js(`(()=>{const k=(t,w)=>{sperrBis=0;return [...T.querySelectorAll('[data-tu="'+t+'"]')].find(e=>w===undefined||e.dataset.w===w).click()};k('eintragen');for(const c of '45')k('taste',c);k('feld','dosis');k('taste','4');k('fragen');k('ja');k('note','passend');k('fertig');k('tab','verlauf');k('tab','daten');k('tab','heute');return{n:W.eintraege.length,note:W.eintraege[0].note,klasse:T.className,quer:document.documentElement.scrollWidth>innerWidth}})()`);
aus.fehler=fehler; console.log(JSON.stringify(aus,null,1)); ws.close(); c.kill();
