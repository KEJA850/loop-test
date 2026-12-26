// Dieselben Fälle wie Lauf D2 am Mac, hier mit Chrome statt WebKit: node d2.mjs [Fall]
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { gruppe, hier, warte } from './huelle.mjs';

const neue = (a, davor) => a.protokoll().eintraege.length - davor;
/** Drückt „Ja“, falls die Frage noch dasteht. So wie sie es täte. */
const macheFertig = async a => {
  await a.steht(20);
  const x = await a.schritt('ja?');
  if (x) throw Error(x);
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
    // Gerundet wird im Kern (Vertrag 4.1), der gespielte Loop liefert krumme Zahlen wie der echte
    await a.k('fertig');
    await a.bis('Wirkt noch', () => a.her.at(-1).wirkt);
    await warte(300);
    p('„Wirkt noch“ wie in der Vorlage, 0,1 IE und ganze Gramm', /Wirkt noch -?\d+,\d IE, \d+ g /.test(await a.text()), (await a.text()).match(/Wirkt noch.{0,30}/)?.[0]);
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
    // Eines von drei Malen ist verbraucht. Der Schalter gilt nach dem Neustart weiter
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
  // Die echte Seite fragt nach 15 Sekunden mit demselben `laden` nach. Das darf die Zeit nicht verlängern (Entscheidung 27)
  'Kern schweigt nach laden, Notseite': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await warte(500);
    // Nichts überholt eine verzögerte Antwort. Ab hier kommt vom Kern also gar nichts mehr an
    await a.sage('verzoegert', { zahl: 3600 });
    await a.seite.js('holeStand("alt")');
    await warte(300);
    await a.sage('wirfweg');
    const beginn = Date.now();
    await a.bis('neue Seite', () => a.seiten === 2);
    await a.bis('Notseite', () => a.notseite, 50);
    const dauer = Date.now() - beginn;
    p('nach rund 30 Sekunden', dauer > 28000 && dauer < 35000, dauer);
    p('ohne noch eine Webansicht zu bauen', a.seiten === 2, a.seiten);
    await a.neustart();
    await a.steht(20);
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
  'Datendatei liest das PC-Programm': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await a.k('fragen');
    await a.k('ja');
    await a.bis('Loops Zahl', () => a.protokoll().eintraege.at(-1).vergleich === 'da');
    await a.sage('tief');
    await a.k('fertig');
    await a.k('tab', 'daten');
    await a.k('vorbereiten');
    await a.bis('Teilen-Menü', () => a.ereignisse.some(e => e.teilen));
    const [daten, notizen] = a.ereignisse.find(e => e.teilen).teilen;
    p('Namen', /^loop-test-\d{4}-\d\d-\d\d\.json$/.test(daten) && /^notizen-\d{4}-\d\d-\d\d\.txt$/.test(notizen), [daten, notizen]);
    const ordner = mkdtempSync(join(tmpdir(), 'datei-'));
    try {
      writeFileSync(join(ordner, daten), a.lies('teilen/' + daten));
      // Dieselbe Prüfung wie T6a Nr. 4: Jeder Hinweis ist rot
      const sagt = execFileSync('python', ['-B', '-X', 'utf8', '-c', 'import sys; sys.path.insert(0, sys.argv[1]); import app_daten; d = app_daten.lies(open(sys.argv[2], encoding="utf-8").read()); print("|".join(d.hinweise))', join(hier, '../../../loop-auswertung'), join(ordner, daten)], { encoding: 'utf8' }).trim();
      p('kein Hinweis außer „Prüfbau“', sagt.split('|').every(h => !h || /Prüfbau/.test(h)), sagt);
    } finally { rmSync(ordner, { recursive: true, force: true }); }
    const text = a.lies('teilen/' + notizen);
    p('Notizen mit Startprotokoll', /^Erstellt: /m.test(text) && /Loop bekommt 7 Werte/.test(text), text.slice(0, 300));
    p('die eigene Dosis ist drin', JSON.parse(a.lies('teilen/' + daten)).eintraege.at(-1).dosis === 4);
  },
  'Datei lässt sich nicht erstellen': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.sage('dateiScheitert', { zahl: 1 });
    await a.k('tab', 'daten');
    await a.k('vorbereiten');
    await a.sieht('Hat nicht geklappt');
    p('kein Menü', !a.ereignisse.some(e => e.teilen));
    await a.k('vorbereiten');
    await a.bis('beim zweiten Mal geht es', () => a.ereignisse.some(e => e.teilen));
  },
  'Wächter greift': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    await a.dosis();
    await a.k('fragen');
    await a.sage('waechter', { zahl: 1 });
    await a.k('ja');
    await a.sieht('Geh zurück und prüf deine Angaben');
    const z = await a.zeige();
    p('S4 mit dem Satz zum Insulin, nie „Nochmal speichern“', /Nicht nochmal Insulin abgeben/.test(z.text) && !/Nochmal speichern/.test(z.text), z);
    p('nichts gebucht', neue(a, davor) === 0);
  },
  'Suche endet im Hintergrund': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.sage('altere', { zahl: 3 * 3600 });      // der Sensor schweigt seit drei Stunden
    await a.k('tab', 'einstellungen');
    await a.k('verbinden');
    await a.k('suchen');
    await a.sieht('Wird gesucht');
    await a.sage('sucheEndetHinten');
    await a.sage('hinten');
    await warte(300);
    await a.sage('vorne');
    await a.sieht('Kein Sensor gefunden');
    p('nicht mehr „Wird gesucht“', !/Wird gesucht/.test(await a.text()), await a.text());
  },
  ...Object.fromEntries([['unlesbar', 1], ['aus einer anderen Version', 2]].map(([wort, zahl]) => [`Angefangene Eingabe ${wort}`, async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.dosis();
    await a.bis('gesichert', () => a.sicherung()?.felder?.dosis === '4');
    await a.beimStart({ was: 'eingabe_beim_start', zahl });
    await a.neustart();
    await a.steht(20);
    const z = await a.zeige();
    p('„Heute“ mit dem Satz', !z.blatt && /Deine letzte Änderung fehlt vielleicht/.test(z.text), z);
  }])),
  'Protokoll unlesbar, nur der neueste Stand': async ({ p, oeffne }) => {
    const a = await oeffne();
    const davor = a.protokoll().eintraege.length;
    for (const kh of ['20', '30']) { await a.k('eintragen'); await a.k('art', 'Nur Essen'); await a.tipp(kh); await a.k('hypo'); await a.k('fragen'); await a.sieht('Gespeichert'); await warte(500); }
    p('zwei gebucht', neue(a, davor) === 2);
    await a.beimStart({ was: 'protokoll_beim_start', zahl: 1 });
    await a.neustart();
    await a.steht(20);
    p('mit dem Satz', /Deine letzte Änderung fehlt vielleicht/.test(await a.text()), await a.text());
    p('höchstens die letzte fehlt', neue(a, davor) === 1, neue(a, davor));
  },
  'Protokoll ganz unlesbar': async ({ p, oeffne }) => {
    const a = await oeffne();
    await a.beimStart({ was: 'protokoll_beim_start', zahl: 2 });
    await a.neustart();
    await a.steht(20);
    await a.sieht('Deine Einträge lassen sich gerade nicht lesen');
    const kaputt = a.lies('protokoll.json').slice(0, 100);
    p('nichts verändert', kaputt === 'x'.repeat(100), kaputt);
    await a.k('vorbereiten');
    await a.bis('Teilen-Menü', () => a.ereignisse.some(e => e.teilen));
    p('die Dateien, wie sie sind', a.ereignisse.find(e => e.teilen).teilen.includes('protokoll.json'), a.ereignisse);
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
