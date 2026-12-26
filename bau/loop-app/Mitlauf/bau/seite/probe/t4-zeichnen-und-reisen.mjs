// Was der Vertrag in 11.5 an der echten Seite verlangt: Zeichnen unter dem Finger, Textfelder, jeder Zuckerzustand. Dazu Reisen und die Zeitumstellung über die Brücke
import { gruppe, GEBUCHT } from './gruppe.mjs';

const ID = n => `${n.toString(16).toUpperCase().padStart(8, '0')}-7A52-4C0B-9A57-0D1E5B7C2A11`;
await gruppe('Zeichnen und Reisen', async ({ p, app, fall }) => {
  const mitte = (a, sel) => a.js(`(()=>{const r=T.querySelector(${JSON.stringify(sel)}).getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]})()`);
  const maus = (a, art, [x, y]) => a.send('Input.dispatchMouseEvent', { type: art, x, y, button: 'left', buttons: art === 'mouseReleased' ? 0 : 1, clickCount: 1 });
  const zucker = (a, wert) => a.befehl({ tu: 'zucker', zucker: { zustand: 'wert', wert, pfeil: '→', wort: 'stabil' } });

  await fall('Zehn Minuten hinter einer Rückfrage', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('fragen');
    await a.js('probe.knoten=T.querySelector(".frage");probe.seite=T.querySelector(".inhalt")');
    const n = GEBUCHT(a.hin).length + a.hin.filter(x => x.auftrag === 'sichern').length, g = a.hin.filter(x => x.auftrag === 'gezeichnet').length;
    for (let i = 0; i < 10; i++) { await a.minuten(1); await zucker(a, 123 + i); }
    p('die Rückfrage', 'derselbe Knoten, die Seite dahinter ist neu', await a.js('[probe.knoten===T.querySelector(".frage"),probe.seite!==T.querySelector(".inhalt")]'), (await a.js('[probe.knoten===T.querySelector(".frage"),probe.seite!==T.querySelector(".inhalt")]')).every(Boolean));
    p('gesichert wird nichts, was sich nicht geändert hat', n, a.hin.filter(x => x.auftrag === 'sichern').length, a.hin.filter(x => x.auftrag === 'sichern').length === n);
    p('Lebenszeichen', 'nach jedem Stand eines', a.hin.filter(x => x.auftrag === 'gezeichnet').length - g, a.hin.filter(x => x.auftrag === 'gezeichnet').length - g >= 20);
    await a.k('ja'); p('danach „Ja“', 'gebucht mit der ersten Uhrzeit', GEBUCHT(a.hin).at(-1).inhalt.zeit, GEBUCHT(a.hin).at(-1).inhalt.zeit === '2027-02-03T12:41:33.412+01:00');
  });

  await fall('Knopf gedrückt, ein Stand kommt, losgelassen', async () => {
    const a = await app({});
    await a.k('tab', 'daten'); await a.k('tab', 'heute');
    await a.js('sperrBis=0;ruheBis=0');
    const wo = await mitte(a, '.fuss [data-tu=eintragen]');
    await maus(a, 'mousePressed', wo); await zucker(a, 177); await a.js('probe.dabei=T.innerText.includes("177")');
    await maus(a, 'mouseReleased', wo); await a.ruhe();
    p('der Tipp', 'zählt genau einmal, gemalt wurde erst danach', [await a.js('S.blatt'), await a.js('probe.dabei')], await a.js('S.blatt') === 'eintragen' && await a.js('probe.dabei') === false);
    const b = await app({});
    await b.k('eintragen'); await b.tipp('45'); await b.k('feld', 'dosis'); await b.tipp('4'); await b.k('fragen'); await b.js('sperrBis=0;ruheBis=0');
    const ja = await mitte(b, '.frage [data-tu=ja]');
    await maus(b, 'mousePressed', ja); await b.minuten(1); await maus(b, 'mouseReleased', ja); await b.ruhe();
    p('„Ja“ gedrückt, Minute vergeht', 'einmal gebucht', GEBUCHT(b.hin).length, GEBUCHT(b.hin).length === 1);
  });

  await fall('Ein Klick, während die Antwort ankommt', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('fragen'); await a.js('sperrBis=0');
    // Doppeltipp: Der zweite trifft genau dann, wenn der Vergleich erscheint
    a.stoerung = { her: async (t, x) => { await x.js(`vomKern(${JSON.stringify(t)})`); await x.js('[...T.querySelectorAll("button")].forEach(b=>b.click())'); return false; } };
    await a.k('ja'); await a.ruhe(); a.stoerung = null;
    p('alle Knöpfe des neuen Bilds sofort getippt', 'taub: Vergleich steht noch da, einmal gebucht', [(await a.blatt()).slice(0, 40), GEBUCHT(a.hin).length], /^Vergleich/.test(await a.blatt()) && GEBUCHT(a.hin).length === 1);
  });

  await fall('Textfeld', async () => {
    const a = await app({});
    await a.k('notiz'); await a.js('sperrBis=0;ruheBis=0');
    const feld = await mitte(a, 'textarea');
    await maus(a, 'mousePressed', feld); await maus(a, 'mouseReleased', feld);
    await a.send('Input.insertText', { text: 'Alles gut' }); await a.ruhe();
    await a.js('probe.feld=T.querySelector("textarea")');
    await a.minuten(1); await zucker(a, 166);
    p('Stand kommt beim Schreiben', 'dasselbe Feld, noch der alte Zucker', await a.js('[probe.feld===document.activeElement,T.innerText.includes("166")]'), JSON.stringify(await a.js('[probe.feld===document.activeElement,T.innerText.includes("166")]')) === '[true,false]');
    await a.uhrLaeuft(); await a.js('document.activeElement.blur()'); await a.warte(700); await a.ruhe();
    p('Feld verlassen, kein Tipp', 'der neue Zucker steht von selbst da', await a.js('T.innerText.includes("166")'), await a.js('T.innerText.includes("166")'));
    await a.js('T.querySelector("textarea").focus();sperrBis=0;ruheBis=0'); await a.minuten(1); await zucker(a, 155);
    const n = GEBUCHT(a.hin).length, ok = await mitte(a, '[data-tu=notizok]');
    await maus(a, 'mousePressed', ok); await maus(a, 'mouseReleased', ok); await a.ruhe();
    p('ein Tipp auf „Speichern“ mit aktivem Textfeld', 'genau ein notiz_anlegen, Blatt zu', [GEBUCHT(a.hin).slice(n).map(x => x.auftrag), await a.js('S.blatt')], GEBUCHT(a.hin).slice(n).map(x => x.auftrag).join() === 'notiz_anlegen' && await a.js('S.blatt') === null && !await a.blatt());
    p('gespeichert', 'mit der Uhrzeit vom ersten Buchstaben', GEBUCHT(a.hin).at(-1).inhalt.zeit, /T12:41:33\.412/.test(GEBUCHT(a.hin).at(-1).inhalt.zeit));
  });

  await fall('Jeder Zustand vom Zucker', async () => {
    const a = await app({}), L = [null, { art: 'wert', wert: 122, zeit: '2027-02-03T12:18:33.412+01:00' }, { art: 'tief', wert: null, zeit: '2027-02-03T12:18:33.412+01:00' }, { art: 'hoch', wert: null, zeit: '2027-02-03T12:18:33.412+01:00' }];
    const gut = a.her.at(-1), schlecht = [];
    let bilder = 0, lauf = gut.laufend + 100;
    for (const [ansicht, blatt] of [['heute'], ['verlauf'], ['daten'], ['einstellungen'], ['heute', 'eintragen'], ['heute', 'notiz'], ['einstellungen', 'verbinden'], ['heute', 'wirkt']]) {
      await a.js(`S=start({ansicht:"${ansicht}"${blatt ? `,blatt:"${blatt}",seite:"Heute"` : ''}});zeichne()`);
      for (const z of ['wert', 'tief', 'hoch', 'alt', 'waermt', 'suche', 'kein_sensor']) for (const l of ['wert', 'tief', 'hoch'].includes(z) ? [null] : L) for (const gegen of z === 'waermt' ? [null, '2027-02-03T13:05:00.000+01:00'] : [null]) {
        const da = ['wert', 'tief', 'hoch'].includes(z), n = { ...gut, laufend: lauf++, anlass: 'zucker', antwort: null, zucker: { zustand: z, wert: z === 'wert' ? 122 : null, pfeil: z === 'wert' ? '→' : null, wort: z === 'wert' ? 'stabil' : null, zeit: da ? '2027-02-03T12:39:33.412+01:00' : null, letzter: l }, sensor: { ...gut.sensor, suche: z === 'suche', erster_wert_gegen: gegen } };
        await a.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`);
        const t = await a.text(); bilder++;
        if (/undefined|NaN|null|Invalid|\[object/.test(t)) schlecht.push([z, l?.art, ansicht, blatt, t.match(/.{30}(undefined|NaN|null|Invalid|\[object).{20}/)?.[0]]);
        if (ansicht === 'heute' && !blatt && l && !da && z === 'alt' && !t.includes(`Letzter Wert ${l.art === 'wert' ? 122 : l.art.toUpperCase()} vor 23 Min.`)) schlecht.push([z, l.art, t.slice(0, 120)]);
      }
    }
    p(`${bilder} Bilder`, 'kein Mangel, „Letzter Wert TIEF vor 23 Min.“', schlecht.slice(0, 3), !schlecht.length && bilder > 180);
  });

  await fall('Kleine Widersprüche', async () => {
    const a = await app({});
    const gut = a.her.at(-1); let lauf = gut.laufend + 50;
    for (const [was, mach, soll] of [
      ['Zucker in der Zukunft', n => { n.zucker.zeit = '2027-02-03T12:50:00.000+01:00'; }, /– –/],
      ['alt ohne letzten Wert', n => { Object.assign(n.zucker, { zustand: 'alt', wert: null, pfeil: null, wort: null, zeit: null, letzter: null }); }, /Noch kein Sensor verbunden/],
      ['wirkt zu alt', n => { n.wirkt.um = '2027-02-03T12:38:00.000+01:00'; }, /Wirkt noch –/],
      ['wirkt aus der Zukunft', n => { n.wirkt.um = '2027-02-03T12:45:00.000+01:00'; }, /Wirkt noch –/],
      ['Hinweis nicht in den Lagen', n => { n.lagen = ['mitteilungen_aus', 'update']; n.hinweis = 'senden'; }, /Zeit für ein Update/],
      ['nicht gefunden neben einem Wert', n => { n.sensor.nicht_gefunden = true; }, /122/]
    ]) {
      const n = structuredClone(gut), davor = a.hin.length; n.laufend = lauf++; n.anlass = 'minute'; n.antwort = null; mach(n);
      await a.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); await a.ruhe();
      const neu = a.hin.slice(davor).map(x => x.auftrag);
      p(was, `${soll}, gezeichnet und gemeldet, kein stand_holen`, [(await a.text()).slice(0, 170), neu], soll.test(await a.text()) && (neu.includes('fehler_melden') || was === 'wirkt aus der Zukunft') && neu.includes('gezeichnet') && !neu.includes('stand_holen'));
    }
  });

  await fall('„Wirkt noch“ und „vor 2 Min.“ laufen von selbst', async () => {
    const a = await app({});
    p('am Anfang', 'vor 2 Min., 2,1 IE', (await a.text()).slice(0, 200), /vor 2 Min\..*Wirkt noch 2,1 IE/.test(await a.text()));
    await a.stelleUhr(a.jetzt + 150000); await a.js('takt()'); await a.ruhe();
    p('2,5 Minuten ohne Stand', 'vor 5 Min., Wirkt noch –', (await a.text()).slice(0, 200), /vor [45] Min\..*Wirkt noch –/.test(await a.text()) && !a.hin.some(x => x.auftrag === 'stand_holen'));
  });

  // ---------- Reisen
  const reise = async (a, zone, minuten) => { await a.stelleUhr(a.jetzt + minuten * 60000); await a.kernNur({ tu: 'zone', zone }); await a.befehl({ tu: 'rueckkehr' }); };
  await fall('Vor der Landung getippt', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4');
    await reise(a, 'America/New_York', 540);
    p('nach der Landung', '12:41 steht noch da, dahinter der Hinweis', [(await a.blatt()).match(/Abgegeben.{0,8}/)?.[0], /Neue Uhrzeit am iPhone/.test(await a.text())], /Abgegeben 12:41/.test(await a.blatt()) && /Neue Uhrzeit am iPhone/.test(await a.text()));
    await a.lade();
    p('nach einem Neustart', 'immer noch 12:41', (await a.blatt()).match(/Abgegeben.{0,8}/)?.[0], /Abgegeben 12:41/.test(await a.blatt()));
    await a.k('zeit', 'eintrag'); await a.k('vor', '-5'); await a.k('vor', '-60'); await a.k('vor', '+60');
    p('5 Minuten später gestellt', '12:46 wie in Zürich', (await a.blatt()).slice(0, 120), /12:46/.test(await a.blatt()));
    await a.lade(); p('mitten in der Uhrzeitwahl neu geladen', '12:46', (await a.blatt()).slice(0, 120), /12:46/.test(await a.blatt()));
    await a.k('zeitok'); await a.k('fragen'); await a.k('ja');
    const x = GEBUCHT(a.hin).at(-1), e = (await a.platte()).protokoll.eintraege.at(-1);
    p('gebucht', '12:46 +01:00', [x.inhalt.zeit, e.zeit], x.inhalt.zeit === '2027-02-03T12:46:00.000+01:00' && e.zeit === x.inhalt.zeit);
    await a.k('fertig'); await a.k('eintragen'); await a.k('art', 'Korrektur'); await a.tipp('1'); await a.k('fragen'); await a.k('ja');
    p('danach neu in New York', '−05:00', GEBUCHT(a.hin).at(-1).inhalt.zeit, GEBUCHT(a.hin).at(-1).inhalt.zeit === '2027-02-03T15:41:33.412-05:00');
    await a.k('fertig'); await a.k('tab', 'verlauf');
    p('Verlauf', 'die alten Einträge mit ihrer Uhrzeit von damals', (await a.text()).slice(0, 260), /12:46/.test(await a.text()) && /10:42/.test(await a.text()) && /15:41/.test(await a.text()));
    const stunden = await a.js('S=start();zeichne();[...T.querySelectorAll(".kurve text")].map(t=>t.textContent).filter(t=>/Uhr$/.test(t)).join()');
    p('Stunden an der Kurve', 'New York: 10, 12 und 14 Uhr', stunden, stunden.replace(/\u00a0/g, ' ') === '10 Uhr,12 Uhr,14 Uhr');
  });
  await fall('Dieselbe Minute wie ein Eintrag aus einer anderen Zeitzone', async () => {
    const a = await app({});
    await reise(a, 'Europe/London', 1);
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('zeit', 'eintrag'); await a.k('vor', '+60'); await a.k('vor', '+60');
    const v = (await a.blatt()).match(/\d\d:\d\d/)?.[0]; await a.lade(); const n = (await a.blatt()).match(/\d\d:\d\d/)?.[0];
    p('in London 09:42 gewählt, in Zürich gab es da um 10:42 eine Dosis', '09:42, auch nach dem Neuladen', [v, n], v === '09:42' && n === '09:42');
    await a.k('zeitok'); await a.lade(); await a.k('fragen'); await a.k('ja');
    p('gebucht', '09:42 +00:00', GEBUCHT(a.hin).at(-1).inhalt.zeit, GEBUCHT(a.hin).at(-1).inhalt.zeit === '2027-02-03T09:42:00.000+00:00');
  });
  await fall('Die Zeitzone springt, während sie auf die Antwort wartet', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Pausiert'); await a.k('fragen');
    a.stoerung = { hin: x => x.auftrag !== 'pumpe_anlegen' };
    await a.k('ja'); a.stoerung = null;
    await reise(a, 'Europe/London', 2);
    const b = GEBUCHT(a.hin);
    p('nach der Rückkehr', 'dieselbe Nachricht, der Kern sagt veraltet, dann noch einmal still. Die Mahlzeit bleibt bei 12:41', [b.length, (await a.blatt()).match(/Abgegeben.{0,8}/)?.[0], await a.frage()], (await a.platte()).protokoll.pumpe.filter(x => !x.id.startsWith('0000')).length + (await a.frage() ? 1 : 0) === 1);
    if (await a.frage()) await a.k('ja');
    p('danach', 'die Pause einmal mit +01:00, die Mahlzeit offen mit 12:41', [(await a.platte()).protokoll.pumpe.at(-1).beginn, (await a.blatt()).match(/Abgegeben.{0,8}/)?.[0]], (await a.platte()).protokoll.pumpe.at(-1).beginn === '2027-02-03T12:41:33.412+01:00' && /Abgegeben 12:41/.test(await a.blatt()));
  });
  await fall('Minuten vergehen, während sie auf die Antwort wartet', async () => {
    // Einmal kommen andere Stände noch an, einmal gar nichts
    for (const alles of [false, true]) {
      const a = await app({});
      await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Pausiert'); await a.k('fragen');
      a.stoerung = { her: t => !alles && !JSON.parse(t).antwort };
      await a.k('ja');
      await a.minuten(1); await a.minuten(1); await a.minuten(1);
      a.stoerung = null;
      p(`drei Minuten, ${alles ? 'nichts' : 'keine Antwort'} kommt an`, 'sie wartet weiter', await a.js('WARTE?.name'), await a.js('WARTE?.name') === 'pumpe_anlegen');
      await a.befehl({ tu: 'rueckkehr' });
      p('Antwort nach der Rückkehr', 'die Mahlzeit steht noch bei 12:41, die Pause ist einmal da', [(await a.blatt()).match(/Abgegeben.{0,8}/)?.[0], await a.js('laufend()&&uhr(laufend().zeit)')], /Abgegeben 12:41/.test(await a.blatt()) && await a.js('uhr(laufend().zeit)') === '12:41');
    }
  });
  await fall('Alter Eintrag aus einer anderen Zeitzone verstellt', async () => {
    for (const [lage, id, start, nachher] of [['reise', 0x100, /10:42/, '2027-02-03T10:47:00.000+01:00']]) {
      const a = await app({ lage });
      await a.k('tab', 'verlauf'); await a.k('oeffne', await a.js(`ZAHL_ZU.get("${ID(id)}")`)); await a.k('aendern'); await a.k('zeit', 'eintrag');
      const s = await a.blatt(); await a.k('vor', '-5'); await a.k('zeitok'); await a.k('fragen'); await a.k('ja');
      p(lage, `beginnt bei ${start}, gebucht ${nachher}`, [s.slice(0, 90), GEBUCHT(a.hin).at(-1)?.inhalt.neu], start.test(s) && GEBUCHT(a.hin).at(-1).inhalt.neu.zeit === nachher && a.her.at(-1).antwort?.ok !== false);
    }
  });
  await fall('Uhr der Pumpe offen, das iPhone springt', async () => {
    const a = await app({});
    await a.k('tab', 'einstellungen'); await a.k('pumpenuhrblatt'); await a.k('pumpenuhr', 'nein'); await a.k('vor', '-5');
    const v = (await a.blatt()).match(/\d\d:\d\d/)[0]; await reise(a, 'Europe/London', 10); const w = (await a.blatt()).match(/\d\d:\d\d/)[0]; await a.lade(); const n = (await a.blatt()).match(/\d\d:\d\d/)[0];
    p('12:46, 10 Minuten später', '12:56, auch nach einem Neustart', [v, w, n], v === '12:46' && w === '12:56' && n === '12:56');
    await a.k('zeitok'); await a.k('zeitok');
    p('gespeichert', 'abstand 65', GEBUCHT(a.hin).at(-1).inhalt, GEBUCHT(a.hin).at(-1).inhalt.abstand === 65);
  });
  await fall('Andere Seite der Welt', async () => {
    const a = await app({ lage: 'neuseeland' });
    await a.k('tab', 'einstellungen'); await a.k('werteblatt'); await a.k('wert', 'Basalrate');
    const o = a.her.at(-1).protokoll.pumpenuhr.at(-1).abstand;
    p(`Pumpe ${o}, iPhone 780`, 'nie mehr als 12 Stunden Unterschied', (await a.blatt()).match(/Deine Pumpe zeigt[^.]*\./)?.[0], !/(1[3-9]|2\d) Stunden/.test(await a.blatt()));
  });
  await fall('Zeitumstellung', async () => {
    const a = await app({ umgebung: { jetzt: '2027-03-28T01:58:20.000+01:00' }, lage: 'normal' });
    await a.stelleUhr(Date.parse('2027-03-28T01:58:20.000+01:00')); await a.lade();
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4');
    await a.minuten(4);
    p('um 03:02 Sommerzeit', '01:58 steht noch da', (await a.blatt()).match(/Abgegeben.{0,8}/)?.[0], /Abgegeben 01:58/.test(await a.blatt()));
    await a.k('zeit', 'eintrag'); await a.k('vor', '0'); p('„Jetzt“', '03:02', (await a.blatt()).slice(0, 90), /03:02/.test(await a.blatt())); await a.k('vor', '+5'); p('5 Minuten früher', '01:57', (await a.blatt()).slice(0, 90), /01:57/.test(await a.blatt())); await a.k('zeitok'); await a.k('fragen'); await a.k('ja');
    p('gebucht', '01:57 +01:00', GEBUCHT(a.hin).at(-1).inhalt.zeit, GEBUCHT(a.hin).at(-1).inhalt.zeit === '2027-03-28T01:57:00.000+01:00' && a.her.findLast(n => n.antwort?.auftrag === 'eintrag_anlegen').antwort.ok);
  });
});
