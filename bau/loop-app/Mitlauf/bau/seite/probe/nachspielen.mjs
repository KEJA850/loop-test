// Spielt am PC aufgenommene Klickwege über die Brücke nach. Nach jedem Klick muss derselbe Text dastehen.
// node nachspielen.mjs <aufnahme.json oder Ordner …> [--von=0/1] [--zeit=50] [--zeig=6] [--je=12] [--merk=<Datei>]
// --neustart=3: nach jedem dritten Klick (zufällig) die Seite wegwerfen und neu laden, wenn etwas offen ist
// --je: so viele Wege je Aufnahme, gleichmäßig verteilt. --merk: was schon lief, läuft beim nächsten Aufruf nicht noch einmal
import { readFileSync, readdirSync, existsSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { oeffneApp, starteChrome } from './app.mjs';

const args = process.argv.slice(2), dateien = args.filter(a => !a.startsWith('--')), schalter = n => args.find(a => a.startsWith(`--${n}`))?.split('=')[1];
const [teil, teile] = (schalter('von') ?? '0/1').split('/').map(Number), ende = Date.now() + 1000 * (schalter('zeit') ?? 50);
const je = +(schalter('je') ?? 1e9), merkdatei = schalter('merk'), merk = merkdatei && existsSync(merkdatei) ? JSON.parse(readFileSync(merkdatei, 'utf8')) : {};
const alle = dateien.flatMap(d => d.endsWith('.json') ? [d] : readdirSync(d).filter(n => n.endsWith('.json')).map(n => join(d, n)));
const gesehen = new Set();
const wege = alle.flatMap(d => {
  // Dieselbe Klickfolge aus derselben Lage zählt einmal
  const l = JSON.parse(readFileSync(d, 'utf8')).wege.map((w, i) => ({ ...w, name: `${d.split(/[\\/]/).at(-1)}#${i}` })).filter(w => { const k = w.lage + JSON.stringify([w.protokoll.eintraege.length, w.protokoll.pumpe, w.schritte.map(s => [s.tu, s.stelle, s.wert])]); return !gesehen.has(k) && gesehen.add(k); });
  return l.filter((_, i) => l.length <= je || Math.floor(i * je / l.length) !== Math.floor((i - 1) * je / l.length));
}).filter((_, i) => i % teile === teil).filter(w => !(w.name in merk));

// Was am PC gespielt ist und über die Brücke anders sein darf
// Der Kern bekommt Zahlen: Aus „0,9“ getippt wird überall „0,90“, wie an der Pumpe. Am PC bleibt stehen, was sie getippt hat
export const gleiche = t => t.replace(/[\u00ad\u200b]/g, '').replace(/\s+/g, ' ').trim().replace(/(\d,\d)(?!\d)/g, '$10').replace(/Neu seitdem.*?(?=Bitte alle)/, 'Neu seitdem … ');
// Loops Zahl, wie sie am PC gespielt ist (loopWert in gespielt.js)
export const loopZahl = (e, w) => {
  const x = w.zusatz, null0 = { null2: 'bereich', null3: 'unter_bereich', null4: 'klein' }[w.lage] || 'tief';
  if (w.lage === 'unklar') return { ergebnis: { art: 'keine', grund: 'unklar', fehler: 'gespielt' } };
  const tief = w.lage.startsWith('null') || x.faellt || x.zucker.zustand === 'wert' && x.zucker.wert < x.sicher || !x.zucker.zeit && x.finger < x.sicher;
  const roh = tief ? 0 : Math.max(0, Math.round((e.art === 'mahlzeit' ? e.gramm / 13.2 : 0.8) * 20) / 20);
  return { ie: Math.min(roh, w.max), begrenzt: roh >= w.max, null_grund: roh ? null : null0 };
};
const neustart = +(schalter('neustart') ?? 0);
let saat = +(schalter('saat') ?? 1), neustarts = 0;
const zufall = () => { saat = saat * 48271 % 2147483647; return saat / 2147483647; };
let klicks = 0, gut = 0, rot = 0, uebersprungen = 0;
const chrome = await starteChrome(), gruende = {};
for (const w of wege) {
  if (Date.now() > ende) { uebersprungen++; continue; }
  const maxi = w.protokoll.werte.findLast(x => x.name === 'Maximaler Bolus').zeilen[0][1];
  let app, wo = 'Start', fehler = null, schritt = 0;
  try {
    const lagen = w.zusatz.lagen.filter(l => !['uhr_neu', 'aenderung_fehlt', 'uhr_falsch', 'lernt'].includes(l));
    const q = w.zusatz.zucker;
    app = await oeffneApp({ chrome, uhr: w.jetzt, protokoll: w.protokoll, eigenes: w.eigenes, zusatz: w.zusatz, umgebung: { jetzt: new Date(w.jetzt + 36e5).toISOString().slice(0, 23) + '+01:00', zone: 'Europe/Zurich', lagen, uhr_falsch: w.zusatz.lagen.includes('uhr_falsch'), sensor_da: w.zusatz.sensor, suche_seit: null, zucker: { ...q, zustand: q.zustand === 'alt' || q.zustand === 'waermt' ? q.zustand : q.zustand } } });
    if (w.ansicht !== 'heute') await app.k('tab', w.ansicht);
    // Nach einem Textfeld wartet das Zeichnen 0,3 Sekunden. Darum bei einem Unterschied noch einmal hinsehen
    const pruefe = async (soll, meldung) => {
      for (let i = 0; i < 6; i++) { fehler = null; await einmal(soll, meldung); if (!fehler) return; await app.warte(100); }
    };
    // Die Meldung läuft nach 3 Sekunden ab, und nach dem Neuladen ist sie weg. Verglichen wird sie nur, wenn sie auf beiden Seiten dasteht
    const eng = (text, meldung) => gleiche(text).replace(/ /g, '').replace(gleiche(meldung || '').replace(/ /g, ''), '');
    const einmal = async (soll, meldung = '') => {
      const [ist, dort] = await app.js('(()=>{const t=T.cloneNode(true);t.querySelectorAll(".status").forEach(e=>e.remove());t.querySelectorAll("textarea").forEach(e=>{e.textContent=""});return [t.textContent,S.meldung]})()');
      if (meldung && dort && gleiche(meldung) !== gleiche(dort)) { fehler = `Meldung am PC: ${meldung}\n      App: ${dort}`; return; }
      const x = eng(ist, dort), s = eng(soll, meldung);
      if (x === s) return;
      let i = 0; while (x[i] === s[i]) i++;
      fehler = `PC: …${s.slice(Math.max(0, i - 60), i + 130)}\n      App: …${x.slice(Math.max(0, i - 60), i + 130)}`;
    };
    await pruefe(w.text);
    for (const s of w.schritte) {
      if (fehler) break;
      schritt++; klicks++;
      wo = s.tu ? `${s.tu} ${s.w ?? ''}` : `Text „${s.wert}“`;
      if (w.lage === 'fehler') await app.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: await app.js('S.nochmal') ? 0 : 1 });
      if (s.tu) {
        const f = await app.js(`(()=>{sperrBis=0;const b=T.querySelectorAll('[data-tu="${s.tu}"]')[${s.stelle}];if(!b)return "Knopf fehlt";if(b.disabled)return "Knopf gesperrt";b.click();return ""})()`);
        if (f) { fehler = f + ' | ' + (await app.text()).slice(0, 200); break; }
        await app.ruhe();
      } else await app.schreib(s.feld, s.wert);
      const offen = app.her.at(-1).protokoll.eintraege.find(e => e.vergleich === 'rechnet');
      if (offen) { w.zusatz.finger = app.her.at(-1).protokoll.fingertests.map(f => [f.zeit, f.wert]).sort().at(-1)?.[1]; const x = loopZahl(offen, { ...w, max: maxi }); await app.befehl({ tu: 'loop', fingertest_id: !q.zeit && app.her.at(-1).protokoll.fingertests.at(-1)?.id || null, ...x }); }
      await pruefe(s.text, s.meldung);
      if (app.konsole.length) fehler ??= 'Konsole: ' + app.konsole[0].slice(0, 300);
      const mist = app.hin.find(a => a.auftrag === 'fehler_melden'); if (mist) fehler ??= 'gemeldet: ' + JSON.stringify(mist.inhalt);
      if (neustart && !fehler && zufall() < 1 / neustart && await app.js('!!umschlag(S)')) {
        await app.lade();
        neustarts++; wo += ', danach neu geladen';
        const abgelehnt = app.her.find(n => n.antwort && !n.antwort.ok && n.antwort.auftrag === 'sichern');
        if (abgelehnt) fehler = `sichern abgelehnt: ${JSON.stringify(abgelehnt.antwort)} ${JSON.stringify(app.hin.find(x => x.nummer === abgelehnt.antwort.nummer).inhalt).slice(0, 600)}`; else await pruefe(s.text, s.meldung);
      }
    }
  } catch (e) { fehler = String(e.message).slice(0, 400); }
  await app?.zu();
  if (fehler) { rot++; const g = fehler.slice(0, 60); gruende[g] = (gruende[g] || 0) + 1; if (rot <= (schalter('zeig') ?? 6)) console.log(`ROT ${w.name} (${w.lage}) Schritt ${schritt} von ${w.schritte.length}: ${wo}\n      ${fehler}\n      Weg: ${w.schritte.slice(Math.max(0, schritt - 8), schritt).map(s => s.tu ? s.tu + (s.w ? ':' + s.w : '') : 'Text').join(' > ')}`); }
  else gut++;
  merk[w.name] = fehler ? 'rot' : 'gut';
}
await chrome.zu();
if (merkdatei) writeFileSync(merkdatei, JSON.stringify(merk));
console.log(`${gut} Wege gleich, ${rot} anders, ${uebersprungen} nicht mehr dran, ${klicks} Klicks${neustart ? `, ${neustarts} Neustarts` : ''}`);
process.exit(rot ? 1 : 0);
