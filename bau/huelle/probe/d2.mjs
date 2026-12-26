// Dieselben Fälle wie Lauf D2 am Mac, hier mit Chrome statt WebKit: node d2.mjs [Fall]
import { gruppe, warte } from './huelle.mjs';

const neue = (a, davor) => a.protokoll().eintraege.length - davor;
/** Drückt „Ja“, falls die Frage noch dasteht. So wie sie es täte. */
const macheFertig = async a => {
  await a.steht(20);
  await warte(600);
  if ((await a.zeige()).frage) await a.k('ja');
  await a.sieht('Gespeichert');
};

await gruppe('Hülle mit echter Seite', {
  'Dosis buchen': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    p('Frage', /4,0 IE schon abgegeben/.test((await a.zeige()).frage), await a.zeige());
    await a.k('ja');
    await a.sieht('Gespeichert');
    p('genau einmal', neue(a, davor) === 1);
    await a.bis('Loops Zahl', async () => a.protokoll().eintraege.at(-1).vergleich === 'da');
    // In keinem Stand steht Loops Zahl, bevor die Dosis gebucht war
    const id = a.protokoll().eintraege.at(-1).id;
    await a.bis('Stand mit Loops Zahl', () => a.her.at(-1).protokoll.eintraege.find(e => e.id === id)?.loop);
    const erste = a.her.filter(n => n.protokoll?.eintraege.some(e => e.id === id));
    p('zuerst ohne Zahl', erste[0].protokoll.eintraege.find(e => e.id === id).vergleich === 'rechnet' && erste[0].protokoll.eintraege.find(e => e.id === id).loop === null);
    p('dann mit', erste.at(-1).protokoll.eintraege.find(e => e.id === id).loop?.ie === 4.9, erste.at(-1).protokoll.eintraege.find(e => e.id === id));
    await a.bis('keine Zeit mehr gehalten', async () => (await a.wie()).haelt === 0);
  },
  ...Object.fromEntries([['vor dem Schreiben', 1, 0], ['mitten im Schreiben', 2, 0], ['gleich nach dem Speichern', 3, 0], ['bei Loops Zahl, davor', 1, 1], ['bei Loops Zahl, danach', 3, 1]].map(([wann, zahl, davor]) =>
    [`App endet ${wann}`, async ({ p, oeffne }) => {
      const a = await oeffne();
      const vorher = a.protokoll().eintraege.length;
      await a.dosis();
      await a.k('fragen');
      await a.sage('beende', { zahl, davor });
      await a.k('ja');
      await a.endet();
      const gebucht = neue(a, vorher);
      p('auf der Platte', gebucht === (zahl === 3 || davor ? 1 : 0), gebucht);
      await a.neustart();
      await a.steht(20);
      await warte(600);
      const z = await a.zeige();
      p('gebucht: nie mehr die Frage. Nicht gebucht: die Frage', gebucht ? !z.frage && /Gespeichert: 4,0 IE/.test(z.text) : /4,0 IE schon abgegeben/.test(z.frage), z);
      await macheFertig(a);
      p('genau einmal', neue(a, vorher) === 1, neue(a, vorher));
      p('keine Kennung doppelt', new Set(a.protokoll().eintraege.map(e => e.id)).size === a.protokoll().eintraege.length);
    }])),
  'Seite wegwerfen': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await warte(300);
    for (const wie of ['wirfweg', 'abgestuerzt']) {
      if (wie === 'wirfweg') await a.sage('wirfweg'); else await a.wirfTabWeg(true);
      await a.bis('neue Seite', async () => a.seite && (await a.wie()).wie === 'steht');
      const z = await a.zeige();
      p(`nach ${wie} steht dasselbe da`, z.blatt === 'eintragen' && /45 g/.test(z.text) && /4 IE/.test(z.text), z);
    }
    p('drei Seiten gebaut', a.seiten === 3, a.seiten);
    await a.k('fragen');
    await a.sage('wirfweg');
    await a.steht();
    p('auch die Frage', /schon abgegeben/.test((await a.zeige()).frage), await a.zeige());
  },
  'Sperren und Rückkehr': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.k('ja');
    await a.sage('hinten');      // im selben Moment gesperrt
    const bisher = a.her.length;
    await warte(3000);
    p('im Hintergrund kommt nichts an', a.her.length <= bisher + 1, a.her.length - bisher);
    p('gebucht, gerechnet, abgeglichen', a.protokoll().eintraege.at(-1).vergleich === 'da' && (await a.wie()).haelt === 0, await a.wie());
    await a.sage('vorne');
    await a.sieht('Gespeichert: 4,0 IE');
    p('nie wieder die Frage', !(await a.zeige()).frage);
    p('genau einmal', neue(a, davor) === 1);
    p('dieselbe Seite', a.seiten === 1);
  },
  'Seite antwortet nach der Rückkehr nicht': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await a.sage('hinten');
    a.haengt = true;
    await warte(300);
    await a.sage('vorne');
    const beginn = Date.now();
    await a.bis('neue Seite', () => a.seiten === 2, 10);
    a.haengt = false;
    p('nach rund 5 Sekunden', Date.now() - beginn > 4500 && Date.now() - beginn < 6500, Date.now() - beginn);
    await a.steht();
    const z = await a.zeige();
    p('45 und 4 stehen noch da', /45 g/.test(z.text) && /4 IE/.test(z.text), z);
  },
  'Langsame Antwort': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.sage('verzoegert', { zahl: 3 });
    await a.dosis();
    await a.k('fragen');
    await a.k('ja');
    await a.sieht('Das dauert einen Moment.', 3);
    for (let i = 0; i < 5; i++) await a.seite.js('T.querySelector(\'[data-tu="ja"]\')?.click()');
    await a.sieht('Gespeichert');
    p('genau einmal', neue(a, davor) === 1);
    p('ohne neue Seite', a.seiten === 1);
  },
  'Antwort nach 20 Sekunden': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('verzoegert', { zahl: 20 });
    await a.k('ja');
    await a.sieht('Gespeichert: 4,0 IE', 40);
    p('genau einmal', neue(a, davor) === 1);
    p('ohne Notseite und ohne neue Webansicht', a.seiten === 1 && !a.notseite, a.seiten);
  },
  'Antwort geht verloren': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('verschlucke', { zahl: 1 });
    await a.k('ja');
    await a.sieht('Gespeichert: 4,0 IE', 30);
    p('genau einmal', neue(a, davor) === 1);
  },
  'Speichern scheitert dreimal, dazwischen Neustart': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('scheitert', { zahl: 3 });
    await a.k('ja');
    await a.sieht('Nicht gespeichert');
    p('Satz', /nicht nochmal Insulin abgeben/.test((await a.text())), await a.zeige());
    // Endet die App schon vorher, steht nach dem Neustart noch die Frage davor da. Auch das ist richtig (nächster Fall)
    await a.bis('„Nicht gespeichert“ gesichert', () => a.sicherung()?.frage?.nicht_gespeichert);
    await a.neustart();
    await a.sieht('Nicht gespeichert');
    // Die UserDefaults gibt es hier je Rechner, nicht je Ordner. Darum hier noch einmal von Hand
    await a.sage('scheitert', { zahl: 2 });
    await a.k('ja');
    await warte(800);
    p('noch nichts gebucht', neue(a, davor) === 0);
    await a.k('ja');
    await warte(800);
    await a.k('ja');
    await a.sieht('Gespeichert: 4,0 IE');
    p('genau einmal', neue(a, davor) === 1);
    await a.sage('scheitert', { zahl: 0 });
  },
  'App endet im Moment von Nicht gespeichert': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('scheitert', { zahl: 1 });
    await a.k('ja');
    await a.neustart();
    await a.steht(20);
    await a.sage('scheitert', { zahl: 0 });
    await warte(500);
    const z = await a.zeige();
    p('es steht genau das da, was gesichert war', a.gesichert.frage.nicht_gespeichert ? z.frage === 'Nicht gespeichert' : /4,0 IE schon abgegeben/.test(z.frage), [a.gesichert.frage, z.frage]);
    await a.k('ja');
    await a.sieht('Gespeichert: 4,0 IE');
    p('genau einmal', neue(a, davor) === 1);
  },
  'Dreimal veraltet': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('veraltet', { zahl: 3 });
    await a.k('ja');
    await a.sieht('Geh zurück und prüf deine Angaben');
    p('nichts gebucht', neue(a, davor) === 0);
    p('mit dem Satz zum Insulin', /Nicht nochmal Insulin abgeben/.test(await a.text()), await a.text());
  },
  'Zeichnen scheitert einmal': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await a.sage('zeichnenScheitert', { zahl: 1 });
    await a.sage('zucker', { zahl: 130, pfeil: '→' });
    await a.bis('neue Seite', () => a.seiten === 2);
    await a.steht();
    const z = await a.zeige();
    p('45 und 4 stehen noch da', /45 g/.test(z.text) && /4 IE/.test(z.text), z);
  },
  'Zeichnen scheitert dreimal, Notseite': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.sage('zeichnenScheitert', { zahl: 3 });
    await a.sage('zucker', { zahl: 130, pfeil: '→' });
    await a.bis('Notseite', () => a.notseite);
    await a.sage('sende');
    await a.bis('Teilen-Menü', () => a.ereignisse.some(e => e.teilen));
    await a.sage('geteilt', { ziel: 'com.apple.UIKit.activity.AirDrop' });
    await a.bis('Meldung', async () => (await a.wie()).notseite === 'An AirDrop übergeben.');
    await a.sage('nochmal');
    await a.steht();
    await a.k('tab', 'daten');
    p('zählt als gesendet', !/noch nie/i.test(await a.text()), await a.text());
  },
  'Seite lädt nie': async ({ p, oeffne }) => {
    const a = await oeffne({ starte: false });
    a.laedtNicht = true;
    await a.sage('starte');
    await warte(28000);
    p('30 Sekunden Geduld', a.seiten === 1, a.seiten);
    a.laedtNicht = false;
    await a.bis('zweite Seite', () => a.seiten === 2, 5);
    await a.steht();
  },
  'Foto, Einstellungen und Teilen': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.k('tab', 'einstellungen');
    await a.k('aussehen');
    await a.k('bildwahl');
    await a.bis('Fotowahl', () => a.ereignisse.some(e => e.fotowahl));
    await a.sage('hinten');
    await a.sage('foto');      // Das Foto kommt, während sie weg ist
    await warte(300);
    await a.sage('vorne');
    await a.bis('Foto in der Seite', () => a.seite.js('/^seite:\\/\\/app\\/bild\\/[0-9A-F-]{36}\\.jpg$/.test(A.bild ?? "")'));
    await a.k('modus', 'dunkel');
    await a.bis('dunkel auch an der Webansicht', () => a.ereignisse.some(e => e.modus === 'dunkel'));
    await a.k('abbrechen');
    await a.k('tab', 'daten');
    await a.k('vorbereiten');
    await a.bis('Teilen-Menü', () => a.ereignisse.some(e => e.teilen));
    await a.sage('geteilt', { ziel: 'com.apple.UIKit.activity.Message' });
    await a.sieht('An Nachrichten übergeben.');
  },
  'Neunzig Tage': async ({ p, oeffne }) => {
    const a = await oeffne({ inhalt: '90' });
    const davor = a.protokoll().eintraege.length;
    // In der Seite gemessen. Der Weg durch Rohr und Chrome dauert hier je nach Rechner viel länger als in der App
    await a.seite.js('window.zeiten = []; { const alt = vomKern; window.vomKern = t => { const b = performance.now(); alt(t); zeiten.push(performance.now() - b); }; } 1');
    await a.dosis();
    await a.k('fragen');
    await a.k('ja');
    await a.sieht('Gespeichert');
    p('genau einmal', neue(a, davor) === 1);
    const w = await a.wie();
    console.log(`      gemessen mit Chrome: bis laden ${w.bisLaden.toFixed(2)} s, bis Bild ${w.bisBild.toFixed(2)} s, längstes Bild ${w.laengstesBild.toFixed(2)} s, Stand ${Math.round(w.stand / 1000)} kB`);
    await a.k('fertig');
    await a.k('tab', 'verlauf');
    await a.sage('zucker', { zahl: 130, pfeil: '→' });
    await warte(1000);
    const zeiten = await a.seite.js('zeiten');
    console.log(`      in der Seite, je Stand: ${zeiten.map(x => Math.round(x)).join(', ')} ms`);
    p('jeder Stand unter einer halben Sekunde', zeiten.length >= 3 && Math.max(...zeiten) < 500, zeiten);
  },
  'Einrichtung bis Heute': async ({ p, oeffne }) => {
    const a = await oeffne({ inhalt: 'leer' });
    p('Willkommen', /Willkommen/.test(await a.text()), await a.text());
  }
});
