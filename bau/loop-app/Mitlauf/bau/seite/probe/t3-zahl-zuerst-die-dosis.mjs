// Das Wichtigste: Loops Zahl steht nie vor der eigenen Dosis auf dem Bildschirm oder in einer Nachricht. Mitgelesen wird jede Nachricht in beide Richtungen, jedes Bild (auch zwischen zwei Tipps) und alles, was die Seite sich merkt
import { gruppe } from './gruppe.mjs';

await gruppe('Loops Zahl erst nach der Dosis', async ({ p, app, fall }) => {
  // Eine Zahl, die sonst nirgends vorkommt: 7,35 IE, genau 7,3837
  const ZAHL = /(?<![\d.])7[.,]35(?!\d)|7[.,]3837/;
  const horch = a => a.js(`(()=>{
    probe.bilder=[];const R=/(?<![\\d.])7[.,]35(?!\\d)|7[.,]3837/;
    const schau=()=>{const h=document.documentElement.outerHTML;if(R.test(h))probe.bilder.push({um:performance.now(),dosis:/Deine Dosis|Du<\\/span>/.test(h),vergleich:!!T.querySelector(".vergleich,.paar")})};
    new MutationObserver(schau).observe(document,{subtree:true,childList:true,attributes:true,characterData:true});
    probe.merkt=()=>R.test(JSON.stringify([W,S,STAND,WARTE,GESCHEITERT,Object.values(GEMALT).map(g=>g.text)]));
  })()`);
  const sauber = async (a, wann) => {
    const her = a.her.filter(n => ZAHL.test(JSON.stringify(n))).length, hin = a.hin.filter(n => ZAHL.test(JSON.stringify(n))).length;
    const x = [her, hin, await a.js('probe.bilder.length'), await a.js('probe.merkt()'), ZAHL.test(await a.text())];
    p(wann, 'nirgends: 0 Nachrichten, 0 Bilder, nichts gemerkt', x, x[0] === 0 && x[1] === 0 && x[2] === 0 && !x[3] && !x[4]);
  };
  for (const [art, tippe, womit] of [
    ['Mahlzeit', async a => { await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); }],
    ['Mahlzeit mit Pen', async a => { await a.tipp('80'); await a.k('feld', 'dosis'); await a.tipp('9'); }, 'pen'],
    ['Korrektur', async a => { await a.k('art', 'Korrektur'); await a.tipp('2'); }]
  ]) {
    await fall(art, async () => {
      const a = await app({});
      await horch(a);
      await a.k('eintragen'); await sauber(a, `${art}: Blatt offen`);
      await tippe(a); await sauber(a, `${art}: getippt`);
      await a.minuten(1); await a.befehl({ tu: 'zucker', zucker: { zustand: 'wert', wert: 150, pfeil: '↗', wort: 'steigt' } });
      await sauber(a, `${art}: Minute und Zucker dazwischen`);
      await a.k('fragen'); await sauber(a, `${art}: Rückfrage`);
      await a.k('nein'); await a.k('fragen'); await a.lade(); await horch(a);
      await sauber(a, `${art}: neu geladen`);
      await a.k('ja', womit); await sauber(a, `${art}: gebucht, Loop rechnet`);
      const t = await a.blatt();
      p(`${art}: solange er rechnet`, 'die eigene Dosis steht da, „Loop rechnet noch“, keine Bewertung, kein Balken von Loop, „Wirkt noch“ ohne Zahl', t, /^Vergleich.*Deine Dosis.*Loop rechnet noch\. Fertig$/.test(t) && await a.js('!T.querySelector("[data-tu=note]")&&!T.querySelector("i.loop,.balken .loop")&&WIRKT()===null'));
      await a.k('fertig'); await a.k('tab', 'verlauf'); await sauber(a, `${art}: im Verlauf`);
      await a.stelleUhr(a.jetzt + 8000); await a.js('takt()'); await a.ruhe(); await sauber(a, `${art}: 8 Sekunden später`);
      await a.befehl({ tu: 'loop', ie: 7.3837 });
      const s = a.her.at(-1).protokoll.eintraege.at(-1);
      p(`${art}: jetzt ist sie da`, 'im selben Stand wie die gespeicherte Dosis', [s.vergleich, s.loop, s.dosis], s.vergleich === 'da' && s.loop.ie === 7.35 && s.dosis > 0);
      await a.k('oeffne', await a.js(`ZAHL_ZU.get("${s.id}")`));
      p(`${art}: im Eintrag`, 'zuerst „Deine Dosis“, dann „Loops Vorschlag 7,35 IE“', (await a.blatt()).slice(0, 300), /Deine Dosis.*Loops Vorschlag 7,35 IE/.test(await a.blatt()));
      const b = await a.js('probe.bilder');
      p(`${art}: jedes Bild mit der Zahl`, 'zeigt auch die eigene Dosis oder keinen Vergleich', b.length, b.every(x => !x.vergleich || x.dosis));
    });
  }
  await fall('Deckt sie im offenen Vergleich auf', async () => {
    const a = await app({});
    await horch(a);
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('fragen'); await a.k('ja');
    await sauber(a, 'rechnet');
    await a.befehl({ tu: 'loop', ie: 7.3837 });
    const sofort = await a.js('!!T.querySelector(".vergleich")?.classList.contains("offen")');
    await a.warte(700);
    p('Balken', 'zuerst zu, nach 0,4 Sekunden offen', [sofort, await a.js('!!T.querySelector(".vergleich")?.classList.contains("offen")')], await a.js('!!T.querySelector(".vergleich")?.classList.contains("offen")'));
  });
  await fall('Ein kaputter Kern nennt die Zahl zu früh', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('fragen');
    a.stoerung = { her: async (t, x) => { const n = JSON.parse(t); const e = n.protokoll?.eintraege.find(y => y.vergleich === 'rechnet'); if (!e) return true; Object.assign(e, { loop: { ie: 7.35, begrenzt: false, null_grund: null, fingertest_id: null }, ohne_vergleich: 'alt', note: 'passend' }); await x.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false; } };
    await a.k('ja');
    const t = await a.blatt();
    p('Stand mit „rechnet“ und einer Zahl', 'die Seite zeigt sie trotzdem nicht', t, /Loop rechnet noch\. Fertig$/.test(t) && !ZAHL.test(await a.js('T.innerHTML')) && !await a.js('/7[.]35/.test(JSON.stringify(W))') && a.hin.some(x => x.auftrag === 'fehler_melden'));
  });
});
