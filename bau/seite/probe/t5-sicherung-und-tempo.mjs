// Was der Kern beim Laden mitgibt (Vertrag 6.3): schon Erledigtes, Unvollständiges, Verschwundenes. Dazu, ob die Seite nach 90 Tagen noch schnell ist
import { gruppe, GEBUCHT } from './gruppe.mjs';

await gruppe('Sicherung und Tempo', async ({ p, app, fall }) => {
  // Neu laden, dabei die Sicherung verändern
  const ladeMit = async (a, mach) => {
    a.stoerung = { her: async (t, x) => { const n = JSON.parse(t); if (n.anlass !== 'laden') return true; mach(n.sicherung); await x.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false; } };
    await a.lade();
    a.stoerung = null;
  };
  await fall('Pumpen-Teil ist schon gespeichert', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Weniger'); await a.tipp('30'); await a.k('feld', 'dauer'); await a.tipp('2'); await a.k('fragen');
    const alt = await a.js('S.teile');
    await ladeMit(a, s => { s.erledigt = ['pumpe']; });
    const neu = await a.js('S.teile');
    p('danach', 'die Mahlzeit steht da, keine Rückfrage zur Pumpe', [(await a.blatt()).slice(0, 150), await a.frage()], /45 g.*4 IE/.test(await a.blatt()) && !await a.frage());
    p('Kennungen', 'die Mahlzeit behält ihre, die Pumpe bekommt neue', [alt, neu], alt.haupt.nummer === neu.haupt.nummer && alt.haupt.id === neu.haupt.id && alt.pumpe.nummer !== neu.pumpe.nummer && alt.pumpe.id !== neu.pumpe.id);
    await a.k('art', 'Pumpe'); p('Pumpe', 'leer', await a.js('[S.pumpe,S.rate,S.dauer]'), JSON.stringify(await a.js('[S.pumpe,S.rate,S.dauer]')) === '[null,"",""]');
  });
  await fall('Lieblingsessen ist schon gespeichert', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('52'); await a.k('essen'); await a.k('favneu'); await a.schreib('favname', 'Müsli');
    await ladeMit(a, s => { s.erledigt = ['lieblingsessen']; });
    p('danach', 'das Blatt „Essen“ mit 52 g darunter', [await a.js('S.blatt'), await a.js('S.kh')], await a.js('S.blatt') === 'essen' && await a.js('S.kh') === '52');
  });
  await fall('Eingabe passt nicht', async () => {
    for (const [was, mach] of [['die Uhrzeit fehlt', i => { delete i.zeiten.zeit; }], ['ein Zeitpunkt ist Unsinn', i => { i.zeiten.zeit = 'morgen'; }], ['der Bezug ist verschwunden', i => { i.bezug = { art: 'eintrag', id: '0000FFFF-7A52-4C0B-9A57-0D1E5B7C2A11', beim_oeffnen: { alte_staende: 0 } }; }], ['unbekannte Rückfrage', i => { i.frage = { tu: 'dosis', womit: null, nicht_gespeichert: true, tun: null, titel: null, text: null }; i.felder.kh = null; i.felder = null; }]]) {
      const a = await app({});
      await a.k('eintragen'); await a.tipp('45');
      await ladeMit(a, s => mach(s.inhalt));
      const v = a.letzter('sicherung_verwerfen');
      p(was, '„Heute“ mit „Deine letzte Änderung fehlt vielleicht.“, verworfen mit „feld“, nie ein halb gefülltes Blatt', [v?.inhalt, await a.blatt(), (await a.text()).slice(0, 110)], v?.inhalt.warum === 'feld' && !await a.blatt() && /Deine letzte Änderung fehlt vielleicht/.test(await a.text()));
      await a.k('eintragen'); await a.tipp('7'); await a.lade();
      p(was + ', danach', 'neue Eingaben werden wieder gesichert', await a.js('S.kh'), await a.js('S.kh') === '7');
    }
  });
  await fall('Zweimal geladen, ohne zu zeichnen', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45');
    for (let i = 0; i < 3; i++) { a.stoerung = { hin: x => x.auftrag !== 'gezeichnet' }; await a.lade(); }
    a.stoerung = null;
    p('beim dritten Mal', 'ohne die Eingabe, mit dem Satz', [await a.blatt(), (await a.text()).slice(0, 110)], !await a.blatt() && /Deine letzte Änderung fehlt vielleicht/.test(await a.text()));
  });
  await fall('90 Tage', async () => {
    const zwei = n => String(n).padStart(2, '0'), ID = n => `${n.toString(16).toUpperCase().padStart(8, '0')}-7A52-4C0B-9A57-0D1E5B7C2A11`;
    const p0 = JSON.parse((await import('node:fs')).readFileSync(new URL('../../beispiele/lage/normal.json', import.meta.url), 'utf8')).protokoll, tag = d => new Date(Date.parse('2026-11-05T00:00:00Z') + d * 864e5).toISOString().slice(0, 10);
    const vorlage = p0.eintraege.find(e => e.vergleich === 'da' && e.gramm), e = [];
    for (let d = 0; d < 90; d++) for (let i = 0; i < 9; i++) { const t = `${tag(d)}T${zwei(7 + i)}:${zwei(i * 6)}:12.345+01:00`; e.push({ ...vorlage, id: ID(5000 + e.length), zeit: t, eingabe: t, essen_zeit: t, bewertungen: [], frueher: [], loop: { ...vorlage.loop, berechnet: t, zucker_zeit: t } }); }
    const ab = '2026-11-04T09:10:22.500+01:00', setze = l => l.map(x => ({ ...x, ab, eingabe: ab }));
    const a = await app({ protokoll: { ...p0, test_beginn: ab, eintraege: [...e, ...p0.eintraege], werte: setze(p0.werte), insulin: setze(p0.insulin), pumpenuhr: setze(p0.pumpenuhr), zeitzonen: [{ ab, zone: 'Europe/Zurich' }], gebucht: [] } });
    const text = JSON.stringify(a.her.at(-1));
    const miss = await a.js(`(()=>{const n=JSON.parse(${JSON.stringify(text)}),l=[];for(let i=0;i<8;i++){n.laufend+=1;n.anlass="minute";n.antwort=null;const t=JSON.stringify(n),a=performance.now();vomKern(t);l.push(performance.now()-a)}return l.sort((a,b)=>a-b)[4]})()`);
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4');
    const tipp = await a.js('(()=>{sperrBis=0;const b=T.querySelector("[data-tu=taste][data-w=\\"0\\"]"),a=performance.now();b.click();return performance.now()-a})()'); await a.ruhe(); await a.k('taste', 'weg');
    const frage = await a.js('(()=>{sperrBis=0;const b=T.querySelector("[data-tu=fragen]"),a=performance.now();b.click();return performance.now()-a})()'); await a.ruhe();
    const ja = await a.js('(()=>{sperrBis=0;const b=T.querySelector("[data-tu=ja]"),a=performance.now();b.click();return performance.now()-a})()'); await a.ruhe();
    const zahlen = { eintraege: e.length + p0.eintraege.length, stand_kB: Math.round(text.length / 1024), stand: Math.round(miss), tipp: Math.round(tipp), rueckfrage: Math.round(frage), ja: Math.round(ja) };
    console.log('  90 Tage, Millisekunden am PC:', JSON.stringify(zahlen));
    p('nach 90 Tagen', 'ein Stand unter 150 ms, ein Tipp unter 100, die Rückfrage unter 300, „Ja“ unter 300', zahlen, miss < 150 && tipp < 100 && frage < 300 && ja < 300 && GEBUCHT(a.hin).length === 1);
  });
});
