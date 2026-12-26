// Jeder Tipp zählt genau einmal, auch über die Brücke. Mit echten Berührungen und der Regel des iPhones: Der Klick zählt nur, wenn noch derselbe Knopf unter dem Finger liegt, und er kommt erst, wenn der nächste Finger schon da ist
// Dazwischen kommt an, was der Kern von sich aus schickt
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gruppe } from './gruppe.mjs';
import { hier } from './app.mjs';

const REGEL = readFileSync(join(hier, '../../../mitlauf-design/tests/runde24/finger/iphone.js'), 'utf8');
const ZUCKER = wert => ({ zustand: 'wert', wert, pfeil: '→', wort: 'stabil', letzter: null });
// Was bestimmt, wohin eine Ziffer geht und was sie heißt. Steht hier von Hand, nicht aus der Seite gelesen
const ZIELE = ['taste', 'feld', 'art', 'pumpe', 'prozent', 'verz', 'zeileneu', 'zeileweg'];
const DAZWISCHEN = {
  nichts: async () => {},
  'die Minute': a => a.minuten(1),
  'neuer Zucker': (a, i) => a.befehl({ tu: 'zucker', zucker: { ...ZUCKER(100 + i * 7), zeit: new Date(a.jetzt + 36e5).toISOString().slice(0, 23) + '+01:00' } }),
  'die Rückkehr': async (a, i) => { if (i) await a.befehl({ tu: 'rueckkehr' }); },      // vor dem ersten Tipp ist das Blatt leer und schließt sich absichtlich
  'Loops Zahl': async (a, i) => { if (!i) await a.befehl({ tu: 'loop', ie: 3.4, null_grund: null }); }
};
// Zweimal: nur mit Klicks, und mit Tasten, die selbst auf die Finger hören
for (const sofort of [false, true]) await gruppe(`Jede Ziffer über die Brücke, ${sofort ? 'Tasten hören selbst' : 'nur Klicks'}`, async ({ p, app, fall }) => {
  const tippe = async (a, knoepfe, dazwischen) => {
    await a.js('erledigt=[];SPAET=true;DRUCK.length=LIEGT.length=VERLOREN.length=0');
    for (const [i, [tu, w]] of knoepfe.entries()) {
      const m = await a.js(`(()=>{sperrBis=0;const b=[...T.querySelectorAll('[data-tu="${tu}"]')].find(b=>${w === undefined ? 'true' : `b.dataset.w===${JSON.stringify(w)}`}&&b.getClientRects().length);if(!b)return null;const r=b.getBoundingClientRect();return {x:r.left+r.width/2,y:r.top+r.height/2}})()`);
      if (!m) throw Error(`Knopf fehlt: ${tu} ${w ?? ''}`);
      await a.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [m] });
      if (i) await a.js('liefere()');
      await dazwischen(a, i);
      await a.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
      await a.warte(12);
    }
    await a.js('while(liefere());SPAET=false');
    await a.ruhe();
    return a.js('VERLOREN.join(" ")');
  };
  // Der Stand ist zu alt oder ein neuer Tag hat begonnen: Ziffern zählen trotzdem, auch während sie den neuen holt und die Antwort dauert. Alles andere holt zuerst
  for (const [name, minuten] of [['Stand 4 Minuten alt', 4], ['neuer Tag', 12 * 60]]) for (const holt of [false, true]) await fall(`${name}${holt ? ', er wird gerade geholt' : ''}`, async () => {
    const a = await app({ lage: 'normal' }), geholt = () => a.hin.filter(x => x.auftrag === 'stand_holen').length;
    await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await a.js(REGEL + `;TASTEN_SOFORT=${sofort}`);
    await a.k('eintragen'); await a.tipp('3');
    await a.stelleUhr(a.jetzt + minuten * 60000);
    a.stoerung = { her: async () => { await a.warte(400); } };      // der Kern antwortet langsam
    if (holt) { await a.js('takt()'); await a.warte(30); }
    const davor = geholt(), weg = await tippe(a, [['taste', 'weg'], ['taste', '4'], ['taste', '5']], async () => {});
    p(`„45“, ${name}`, `45, ${holt ? 'gerade' : 'noch nicht'} geholt`, [(await a.S()).kh, weg, davor], (await a.S()).kh === '45' && !weg && davor === (holt ? 1 : 0));
    a.stoerung = null; await a.ruhe(); await a.js('erledigt=[]');      // ab hier tippt der Test mit Klicks
    p(`nach der Antwort, ${name}`, 'immer noch 45', (await a.S()).kh, (await a.S()).kh === '45');
    if (holt) return;
    // Das Feld zählt wie die Ziffern sofort. Ein anderer Tipp holt zuerst und zählt nicht, danach geht er
    await a.k('feld', 'dosis'); await a.tipp('4,5'); const s = await a.S();
    p(`„Deine Dosis“ und „4,5“, ${name}`, '45 g und 4,5 IE, noch nichts geholt', [s.kh, s.dosis, geholt()], s.kh === '45' && s.dosis === '4,5' && geholt() === 0);
    await a.k('zeit', 'eintrag'); const erst = [(await a.S()).blatt, geholt()];
    await a.k('zeit', 'eintrag');
    p(`„Abgegeben“, ${name}`, 'holt zuerst, beim zweiten Tipp offen', [erst, (await a.S()).blatt], erst[0] === 'eintragen' && erst[1] === 1 && (await a.S()).blatt === 'zeit');
  });
  // Prozent oder IE in der Stunde: Der Schalter bestimmt, was die Ziffern heißen
  await fall('Einheit, Stand alt', async () => {
    const a = await app({ lage: 'normal' });
    await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await a.js(REGEL + `;TASTEN_SOFORT=${sofort}`);
    await a.k('eintragen');
    await a.stelleUhr(a.jetzt + 4 * 60000);
    const weg = await tippe(a, [['art', 'Pumpe']], async () => {}) + await tippe(a, [['pumpe', 'Weniger']], async () => {});
    await a.stelleUhr(a.jetzt + 4 * 60000);
    const weg2 = await tippe(a, [['prozent'], ['taste', '0'], ['taste', ','], ['taste', '5']], async () => {}), s = await a.S();
    p('„Weniger“, „In Prozent“ aus, „0,5“', '0,5 IE in der Stunde', [s.art, s.pumpe, s.prozent, s.rate, weg, weg2], s.pumpe === 'Weniger' && s.prozent === false && s.rate === '0,5' && !weg && !weg2);
  });
  // Vertrag 4.3: Was sie beim Holen tippt, ist gleich gesichert. Kommt die Antwort spät oder nie, steht danach alles da
  for (const [name, nie] of [['nach 2 Sekunden', false], ['nie', true]]) await fall(`Antwort kommt ${name}`, async () => {
    const a = await app({ lage: 'normal' });
    await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await a.js(REGEL + `;TASTEN_SOFORT=${sofort}`);
    await a.k('eintragen');
    await a.stelleUhr(a.jetzt + 4 * 60000);
    a.stoerung = nie ? { hin: x => x.auftrag === 'sichern' } : { her: async () => { await a.warte(2000); } };
    await a.js('sperrBis=0;takt()'); await a.warte(30);
    const weg = await tippe(a, [['taste', '4'], ['taste', '5'], ['feld', 'dosis'], ['taste', '6']], async () => {});
    const felder = a.hin.findLast(x => x.auftrag === 'sichern')?.inhalt.inhalt.felder;
    p(`gesichert, Antwort ${name}`, '45 g und 6 IE, noch bevor etwas zurückkommt', [felder?.kh, felder?.dosis, weg], felder?.kh === '45' && felder?.dosis === '6' && !weg);
    a.stoerung = null;
    if (nie) { await a.js('WARTE.sichtbar=15000;wecke(WARTE)'); await a.warte(100); } else await a.warte(2100);
    await a.ruhe();
    const s = await a.S();
    p(`danach, Antwort ${name}`, 'das Blatt mit 45 g und 6 IE', [s.blatt, s.kh, s.dosis], s.blatt === 'eintragen' && s.kh === '45' && s.dosis === '6');
  });
  // Wartet sie auf eine Buchung, zählt nichts: Dieses Blatt wird gerade gebucht
  await fall('Buchung läuft', async () => {
    const a = await app({ lage: 'normal' });
    await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await a.js(REGEL + `;TASTEN_SOFORT=${sofort}`);
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('fragen');
    a.stoerung = { her: async () => { await a.warte(500); } };
    await a.js('sperrBis=0;T.querySelector(\'[data-tu="ja"]\').click()');
    await a.js('T.querySelectorAll("[inert]").forEach(e=>{e.inert=false})');
    if (await a.js('!!T.querySelector(\'[data-tu="taste"][data-w="5"]\')?.getClientRects().length')) await tippe(a, [['taste', '5'], ['feld', 'kh'], ['taste', '9']], async () => {});
    else await a.js('for(const b of [["taste","5"],["feld","kh"]])FUEHRE(...b)');
    const s = await a.js('JSON.stringify([S.kh,S.dosis])');
    a.stoerung = null; await a.warte(600); await a.ruhe();
    const n = a.letzter('eintrag_anlegen').inhalt;
    p('Ziffern und Felder, während sie bucht', 'zählen nicht', [s, n.gramm, n.dosis], n.gramm === 45 && n.dosis === 4 && a.hin.filter(x => x.auftrag === 'eintrag_anlegen').length === 1 && ['45,4', ','].includes(JSON.parse(s).join()));      // noch dasselbe Blatt oder schon das leere danach
  });
  // Zufall: Folgen aus Feldern, Arten und Ziffern. Dazwischen wird der Stand alt, sie holt gerade einen, ein neuer Tag beginnt, und mit Tasten, die selbst hören, liegen bis zu drei Finger zugleich und kein Klick kommt an
  // Das Soll kommt von derselben Folge, langsam und ungestört auf einer zweiten Seite getippt
  {
    let saat = +process.env.SAAT || 11;
    const z = n => { saat = saat * 48271 % 2147483647; return saat % n; }, falsch = [], was = { Folgen: 0, Tipps: 0, alt: 0, holt: 0, Mitternacht: 0, überlappt: 0 };
    const STAND = 'JSON.stringify([S.blatt,S.art,S.feld,S.kh,S.dosis,S.verz,S.spaeter,S.std,S.pumpe,S.prozent,S.rate,S.dauer,S.zeilen])';
    const WEGE = [a => a.k('eintragen'), async a => { await a.k('tab', 'einstellungen'); await a.k('werteblatt'); await a.k('wert', ['Basalrate', 'Korrekturbereich', 'Maximaler Bolus'][z(3)]); }];
    for (let runde = 0; runde < 24; runde++) await fall(`Zufall, Folge ${runde + 1}`, async () => {
      const s0 = saat, a = await app({ lage: 'normal' }), weg = z(3) ? 0 : 1, s1 = saat;
      await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
      await WEGE[weg](a);
      await a.js(REGEL + `;TASTEN_SOFORT=${sofort};KEINKLICK=${sofort}`);
      const namen = [], liegt = [];
      let nr = 0;
      const los = async i => { const [f] = liegt.splice(i, 1); await a.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [f] }); };
      for (let j = 0; j < 14; j++) {
        const st = z(7);
        if (st === 0) { was.alt++; await a.stelleUhr(a.jetzt + 4 * 60000); }
        if (st === 1) { was.holt++; await a.stelleUhr(a.jetzt + 4 * 60000); a.stoerung = { her: async () => { await a.warte(60); } }; await a.js('sperrBis=0;takt()'); }
        if (st === 2 && !z(3)) { was.Mitternacht++; await a.stelleUhr(a.jetzt + 24 * 36e5); }
        // Der nächste Knopf ist einer, den sie in diesem Moment sieht. Ziffern öfter
        const m = await a.js(`(()=>{sperrBis=0;const oben=Math.max(...[...T.querySelectorAll('.blatt > .blattkopf,.blatt > .test,.blatt > .meldezeile')].map(e=>e.getBoundingClientRect().bottom)),u=T.querySelector('.tasten')?.getBoundingClientRect().top??1e9;const l=[...T.querySelectorAll('.blatt [data-tu]')].filter(b=>${JSON.stringify(ZIELE)}.includes(b.dataset.tu)&&!b.disabled&&b.getClientRects().length).map(b=>{const r=b.getBoundingClientRect();return {tu:b.dataset.tu,w:b.dataset.w,x:r.left+r.width/2,y:r.top+r.height/2,b}}).filter(p=>(p.tu==='taste'||p.y>oben+4&&p.y<u-4)&&document.elementFromPoint(p.x,p.y)?.closest('[data-tu]')===p.b);const t=l.filter(p=>p.tu==='taste'),r=l.filter(p=>p.tu!=='taste');const a=${z(10)}<6&&t.length||!r.length?t:r;const p=a[${z(997)}%a.length];return p&&{tu:p.tu,w:p.w,x:p.x,y:p.y}})()`);
        if (!m) break;      // die Rückfrage ist offen oder das Blatt zu
        const f = { id: ++nr, x: m.x, y: m.y };
        namen.push([m.tu, m.w]);
        was.Tipps++;
        if (liegt.length) was.überlappt++;
        await a.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [f] });
        liegt.push(f);
        if (process.env.LAUT) console.log(runde, j, m.tu, m.w ?? '', st, await a.js('JSON.stringify([LIEGEN.size,Math.round(performance.now()-gerollt),!!SENDET,hingerollt,T.querySelector(".blatt.rollt, .rumpf").scrollTop,S.feld,S.frisch,S.dosis,S.kh])'));
        if (!sofort) { await los(0); await a.warte(8); } else while (liegt.length > 2 || liegt.length && z(2)) await los(z(liegt.length));
      }
      while (liegt.length) await los(0);
      a.stoerung = null; await a.warte(80); await a.ruhe();
      const ist = await a.js(STAND), b = await app({ lage: 'normal' }), merk = saat;
      saat = s1; await WEGE[weg](b);
      for (const [tu, w] of namen) if (await b.da(tu, w)) await b.k(tu, w);
      saat = merk;
      const soll = await b.js(STAND);
      was.Folgen++;
      if (ist !== soll) falsch.push(`Startzahl ${s0}: ${namen.map(x => x.filter(Boolean).join(':')).join(' ')}\n              ist  ${ist}\n              soll ${soll}`);
    });
    await fall('Zufall, alle zusammen', async () => {
      p('Felder, Arten und Ziffern durcheinander', 'jede Ziffer dort, wo sie hingetippt wurde', falsch.length ? `${falsch.length} falsch\n              ` + falsch.slice(0, 3).join('\n              ') : JSON.stringify(was), !falsch.length && was.Tipps > 250 && was.alt > 20 && was.holt > 20 && was.Mitternacht > 5 && (!sofort || was.überlappt > 80));
    });
  }
  for (const [name, dazwischen] of Object.entries(DAZWISCHEN)) await fall(name, async () => {
    const a = await app({ lage: 'normal' });
    await a.send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await a.js(REGEL + `;TASTEN_SOFORT=${sofort}`);
    // Loop rechnet noch an der Dosis davor, während sie schon die nächste eintippt
    await a.k('eintragen'); await a.tipp('20'); await a.k('feld', 'dosis'); await a.tipp('2'); await a.k('fragen'); await a.k('ja'); await a.k('fertig');
    await a.k('eintragen');
    let weg = await tippe(a, [['taste', '5'], ['taste', '5'], ['feld', 'dosis'], ['taste', '4'], ['taste', ','], ['taste', '5']], dazwischen);
    let s = await a.S();
    p(`„55“, Dosis, „4,5“, dazwischen ${name}`, '55 g und 4,5 IE, nichts verloren', [s.kh, s.dosis, weg], s.kh === '55' && s.dosis === '4,5' && !weg);
    const da = a.hin.findLast(x => x.auftrag === 'sichern')?.inhalt.inhalt.felder;
    p(`gesichert, dazwischen ${name}`, 'dasselbe', [da?.kh, da?.dosis], da?.kh === '55' && da?.dosis === '4,5');
    await a.js('sperrBis=0'); await a.k('zeit', 'eintrag');
    const vorher = await a.js('JETZT-S.vor');
    weg = await tippe(a, [['vor', '+5'], ['vor', '+5'], ['vor', '+5']], dazwischen);
    const nachher = await a.js('JETZT-S.vor');
    p(`dreimal „−5“, dazwischen ${name}`, '15 Minuten früher als davor', [vorher - nachher, weg], vorher - nachher === 15 && !weg);
    await a.k('zeitok'); await a.k('fragen'); const f = await a.frage(); await a.k('ja');
    const n = a.letzter('eintrag_anlegen').inhalt;
    p(`gebucht, dazwischen ${name}`, '55 g, 4,5 IE, wie gefragt', [f.slice(0, 60), n.gramm, n.dosis], /4,50? IE/.test(f) && n.gramm === 55 && n.dosis === 4.5);
  });
});
