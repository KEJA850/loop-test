// Jede Störung aus Abschnitt 7 des Vertrags, soweit sie am PC geht, an der echten Seite
import { gruppe, GEBUCHT, fest } from './gruppe.mjs';

await gruppe('Störungen', async ({ p, app, fall }) => {
  const dosis = async (a, kh = '45', d = '4') => { await a.k('eintragen'); await a.tipp(kh); await a.k('feld', 'dosis'); await a.tipp(d); await a.k('fragen'); };
  const neue = async a => (await a.platte()).protokoll.eintraege.filter(e => !e.id.startsWith('0000'));
  const antwortAuf = (a, name) => (text) => { const n = JSON.parse(text); return n.antwort?.auftrag === name; };

  await fall('Speichern scheitert, dann nochmal', async () => {
    const a = await app({});
    await dosis(a);
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 2 });
    await a.k('ja', 'pen');
    p('Fenster', '„Nicht gespeichert“, nicht nochmal Insulin abgeben', await a.frage(), /^Nicht gespeichert Bitte nochmal speichern, nicht nochmal Insulin abgeben\. Deine Pumpe ist nicht betroffen\. Nochmal speichern Zurück$/.test(await a.frage()));
    const s = a.letzter('sichern').inhalt.inhalt;
    p('gesichert', 'nicht gespeichert, mit Pen und der alten Rückfrage', s?.frage, s?.frage?.nicht_gespeichert === true && s.frage.womit === 'pen' && s.frage.tu === 'dosis' && /IE schon abgegeben/.test(s.frage.titel));
    await a.k('ja');
    p('zweites Mal gescheitert', 'dasselbe Fenster', await a.frage(), /^Nicht gespeichert/.test(await a.frage()));
    await a.lade();
    p('nach einem Neustart', 'dasselbe Fenster, sie weiß noch vom Pen', [await a.frage(), await a.js('S.pen')], /^Nicht gespeichert.*nicht nochmal Insulin abgeben/.test(await a.frage()) && await a.js('S.pen') === 'pen');
    await a.k('ja');
    const b = GEBUCHT(a.hin), e = await neue(a);
    p('dritter Versuch', 'dreimal dieselbe Nummer und derselbe Inhalt, einmal gebucht, mit Pen', [b.length, new Set(b.map(x => x.nummer)).size, new Set(b.map(x => JSON.stringify(x.inhalt))).size, e.length, e[0]?.womit], b.length === 3 && new Set(b.map(x => x.nummer + JSON.stringify(x.inhalt))).size === 1 && e.length === 1 && e[0].womit === 'pen');
    p('Bildschirm', 'Vergleich, Loop rechnet noch', await a.blatt(), /^Vergleich.*Loop rechnet noch/.test(await a.blatt()));
  });

  await fall('Nicht gespeichert, zurück und anders', async () => {
    const a = await app({});
    await dosis(a);
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
    await a.k('ja');
    await a.k('nein');
    p('Blatt', 'alles steht noch da', await a.blatt(), /45 g.*4 IE/.test(await a.blatt()));
    await a.k('feld', 'dosis');
    await a.tipp('5');
    await a.k('fragen');
    await a.k('ja');
    const e = await neue(a);
    p('danach', 'gebucht ist nur 5 IE', e.map(x => x.dosis), e.length === 1 && e[0].dosis === 5);
  });

  await fall('Nochmal speichern nach einer anderen Rückfrage', async () => {
    const a = await app({});
    const scheitere = () => a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
    await a.k('eintragen'); await a.tipp('43'); await a.k('feld', 'dosis'); await a.tipp('4'); await a.k('art', 'Nur Essen'); await a.k('fragen');
    await scheitere(); await a.k('ja'); await a.k('nein');
    await a.k('art', 'Korrektur'); await a.k('taste', 'weg'); await a.k('art', 'Nur Essen'); await a.k('hypo');
    await scheitere(); await a.k('fragen');
    p('Nur Essen ohne Rückfrage scheitert', 'Nicht gespeichert', await a.frage(), /^Nicht gespeichert/.test(await a.frage()));
    await a.k('ja');
    const e = await neue(a);
    p('Nochmal speichern', 'gespeichert, 43 g', [e.map(x => x.gramm), await a.js('S.meldung')], e.length === 1 && e[0].gramm === 43 && /^Gespeichert/.test(await a.js('S.meldung')));
  });

  await fall('Notiz lässt sich nicht speichern', async () => {
    const a = await app({});
    await a.k('notiz');
    await a.schreib('notiztext', 'Test eins');
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
    await a.k('notizok');
    p('Fenster ohne Insulin', 'Bitte nochmal speichern. Deine Pumpe ist nicht betroffen.', await a.frage(), /^Nicht gespeichert Bitte nochmal speichern\. Deine Pumpe/.test(await a.frage()));
    const s = a.letzter('sichern').inhalt.inhalt;
    p('gesichert', 'nochmal mit dem ganzen Auftrag', s?.frage, s?.frage?.tu === 'nochmal' && s.frage.tun?.auftrag === 'notiz_anlegen' && s.frage.tun.inhalt.text === 'Test eins');
    await a.lade();
    p('nach dem Neuladen', 'dasselbe Fenster', await a.frage(), /^Nicht gespeichert.*Nochmal speichern/.test(await a.frage()));
    await a.k('ja');
    const b = GEBUCHT(a.hin);
    p('nochmal', 'dieselbe Nummer, derselbe Inhalt, einmal gespeichert', b.map(x => x.nummer + JSON.stringify(x.inhalt)), b.length === 2 && b[0].nummer === b[1].nummer && fest(b[0].inhalt) === fest(b[1].inhalt) && (await a.platte()).protokoll.notizen.filter(n => n.text === 'Test eins').length === 1);
  });

  await fall('Bewertung lässt sich nicht speichern', async () => {
    const a = await app({});
    const id = await a.js(`ZAHL_ZU.get("00000100-7A52-4C0B-9A57-0D1E5B7C2A11")`);
    await a.k('oeffne', id);
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
    await a.k('note', 'passend');
    await a.k('ja');
    const b = GEBUCHT(a.hin);
    p('Nochmal speichern', 'zweimal genau dasselbe: passend', b.map(x => [x.nummer, x.inhalt.note]), b.length === 2 && b[0].nummer === b[1].nummer && b.every(x => x.inhalt.note === 'passend'));
    await a.k('note', 'passend');
    p('nochmal getippt', 'neue Nummer, null zum Zurücknehmen', GEBUCHT(a.hin).at(-1).inhalt, GEBUCHT(a.hin).at(-1).inhalt.note === null && GEBUCHT(a.hin).at(-1).nummer !== b[0].nummer);
  });

  await fall('Der Auftrag lag zweimal in der Reihe, der zweite bucht', async () => {
    const a = await app({});
    await dosis(a);
    let halt = null;
    a.stoerung = { hin: (x, text) => { if (x.auftrag !== 'eintrag_anlegen') return true; halt ??= text; return false; } };
    await a.k('ja');
    a.stoerung = null;
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
    await a.befehl({ tu: 'empfange', text: halt });
    p('der erste scheitert', 'Nicht gespeichert', await a.frage(), /^Nicht gespeichert/.test(await a.frage()));
    const n = a.hin.length;
    await a.befehl({ tu: 'empfange', text: halt });
    p('der zweite bucht', 'Vergleich, als hätte sie noch gewartet, danach ein sichern', [(await a.blatt()).slice(0, 60), a.hin.slice(n).map(x => x.auftrag)], /^Vergleich/.test(await a.blatt()) && !await a.frage() && a.hin.slice(n).some(x => x.auftrag === 'sichern'));
    await a.lade();
    p('nach einem Neustart', 'immer noch Vergleich, einmal gebucht', [(await a.blatt()).slice(0, 60), (await neue(a)).length], /^Vergleich/.test(await a.blatt()) && (await neue(a)).length === 1);
  });

  await fall('Erste Antwort bleibt aus', async () => {
    const a = await app({});
    const n = a.hin.length;
    a.stoerung = { hin: x => x.auftrag !== 'laden' };
    await a.lade();
    await a.js('lade.name;wartetAufLaden(LADEN,14)'); await a.warte(1300); await a.ruhe();
    const l = a.hin.slice(n).filter(x => x.auftrag === 'laden');
    p('nach 15 Sekunden', 'dieselbe Nachricht noch einmal, mit derselben Nummer', l.map(x => x.nummer), l.length === 2 && l[0].nummer === l[1].nummer);
  });

  await fall('Wächter', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { her: t => { const n = JSON.parse(t); if (n.antwort?.auftrag !== 'eintrag_anlegen') return true; } };
    // Der Kern antwortet mit einem Programmfehler
    a.stoerung = { hin: async (x, text, app2) => {
      if (x.auftrag !== 'eintrag_anlegen') return true;
      const vorher = app2.her.at(-1), n = { ...vorher, laufend: vorher.laufend + 1, anlass: 'antwort', antwort: { nummer: x.nummer, auftrag: x.auftrag, ok: false, schon_gebucht: false, geschrieben: false, grund: 'speichern', was: 'waechter: eintraege', id: null } };
      app2.her.push(n); await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false;
    } };
    await a.k('ja');
    p('Der Wächter greift', 'S4 mit „Nicht nochmal Insulin abgeben“, nie „Nochmal speichern“', await a.frage(), /^Nicht gespeichert Geh zurück und prüf deine Angaben\. Klappt es nicht, schreib Kevin\. Nicht nochmal Insulin abgeben\. Zurück$/.test(await a.frage()));
    await a.k('nein');
    p('danach', 'das Blatt mit allem', await a.blatt(), /45 g.*4 IE/.test(await a.blatt()));
  });

  await fall('Antwort kommt spät', async () => {
    const a = await app({});
    await dosis(a);
    let halt = null;
    a.stoerung = { her: async t => { if (antwortAuf(a, 'eintrag_anlegen')(t)) { halt = t; return false; } } };
    await a.k('ja');
    p('sofort', 'gesperrt, bevor eine Antwort da ist', await a.js('!!SENDET'), await a.js('!!SENDET'));
    await a.js('sperrBis=0;T.querySelector("[data-tu=nein]").click();T.querySelector("[data-tu=ja]").click()');
    await a.ruhe();
    p('zweiter Tipp auf „Ja“ und „Zurück“', 'zählt nicht', [GEBUCHT(a.hin).length, !!await a.frage()], GEBUCHT(a.hin).length === 1 && /schon abgegeben/.test(await a.frage()));
    await a.warte(1150);
    p('nach 1 Sekunde', 'Das dauert einen Moment.', await a.frage(), /Das dauert einen Moment\./.test(await a.frage()));
    a.stoerung = null;
    await a.zurSeite([halt]);
    p('dann die Antwort', 'Vergleich', await a.blatt(), /^Vergleich/.test(await a.blatt()) && !await a.frage());
    await a.zurSeite([halt]);
    p('dieselbe Antwort noch einmal', 'ändert nichts', await a.blatt(), /^Vergleich/.test(await a.blatt()));
  });

  await fall('Alte Stände kommen zu spät', async () => {
    const a = await app({});
    const alt = structuredClone(a.her.at(-1));
    await a.minuten(1);
    const lauf = a.her.at(-1).laufend, n = a.hin.length;
    for (const nr of [lauf, lauf - 1]) await a.js(`vomKern(${JSON.stringify(JSON.stringify({ ...alt, anlass: 'zucker', antwort: null, laufend: nr, zucker: { ...alt.zucker, wert: 199 } }))})`);
    await a.ruhe();
    p('dieselbe und eine kleinere Nummer', 'übergangen, nichts gezeichnet, nichts gemeldet', [(await a.text()).slice(0, 60), a.hin.slice(n).map(x => x.auftrag)], !/199/.test(await a.text()) && a.hin.length === n);
  });

  await fall('Antwort kommt nie', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { her: async t => !antwortAuf(a, 'eintrag_anlegen')(t) && !['zahl', 'eigene'].includes(JSON.parse(t).anlass) };
    await a.k('ja');
    await a.js('WARTE.sichtbar=14500');
    await a.js('wecke(WARTE)');
    await a.warte(900);
    await a.ruhe();
    const laden = a.hin.filter(x => x.auftrag === 'laden');
    p('nach 15 Sekunden', 'fängt mit einem neuen laden von vorn an', laden.map(x => x.nummer), laden.length === 2 && laden[0].nummer !== laden[1].nummer);
    p('und zeigt die Wahrheit', 'Vergleich, einmal gebucht, keine alte Rückfrage', [await a.blatt(), (await neue(a)).length], /^Vergleich/.test(await a.blatt()) && !await a.frage() && (await neue(a)).length === 1);
  });

  await fall('Antwort kommt nie, Auftrag kam nie an', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { hin: x => x.auftrag !== 'eintrag_anlegen' };
    await a.k('ja');
    a.stoerung = null;
    await a.js('WARTE.sichtbar=14500;wecke(WARTE)');
    await a.warte(900);
    await a.ruhe();
    p('nach 15 Sekunden', 'dieselbe Rückfrage steht wieder da, gebucht ist nichts', [await a.frage(), (await neue(a)).length], /^4,0 IE schon abgegeben/.test(await a.frage()) && (await neue(a)).length === 0);
    await a.k('ja');
    const b = GEBUCHT(a.hin);
    p('noch einmal „Ja“', 'dieselbe Nummer und Kennung, einmal gebucht', b.map(x => [x.nummer, x.inhalt.id]), b.length === 2 && b[0].nummer === b[1].nummer && b[0].inhalt.id === b[1].inhalt.id && (await neue(a)).length === 1);
  });

  await fall('Im Hintergrund zählt die Zeit nicht', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { hin: x => x.auftrag !== 'eintrag_anlegen' };
    await a.k('ja');
    const t = await a.js(`(()=>{const w=gewartet(WARTE);Object.defineProperty(document,"visibilityState",{configurable:true,get:()=>"hidden"});document.dispatchEvent(new Event("visibilitychange"));return w})()`);
    await a.warte(700);
    const t2 = await a.js(`(()=>{const w=gewartet(WARTE);delete document.visibilityState;document.dispatchEvent(new Event("visibilitychange"));return w})()`);
    p('0,7 Sekunden im Hintergrund', 'kommen nicht dazu', [t, t2], t2 - t < 100);
  });

  await fall('Rückkehr während einer Buchung', async () => {
    for (const kam of [true, false]) {
      const a = await app({});
      await dosis(a);
      a.stoerung = { hin: x => kam || x.auftrag !== 'eintrag_anlegen', her: t => !antwortAuf(a, 'eintrag_anlegen')(t) && !['zahl', 'eigene'].includes(JSON.parse(t).anlass) };
      await a.k('ja');
      a.stoerung = null;
      await a.befehl({ tu: 'rueckkehr' });
      const b = GEBUCHT(a.hin);
      p(`Der Auftrag kam ${kam ? '' : 'nicht '}an, die Antwort ging verloren`, 'dieselbe Nachricht noch einmal, Zeichen für Zeichen, dann Vergleich, einmal gebucht', [b.length, JSON.stringify(b[0]) === JSON.stringify(b[1]), (await neue(a)).length, await a.blatt()], b.length === 2 && JSON.stringify(b[0]) === JSON.stringify(b[1]) && (await neue(a)).length === 1 && /^Vergleich/.test(await a.blatt()) && !await a.frage());
    }
  });

  await fall('Der eigene Zeitgeber läuft vor der Rückkehr', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { her: t => !JSON.parse(t).antwort && !['zahl', 'eigene'].includes(JSON.parse(t).anlass) };
    await a.k('ja');
    a.stoerung = null;
    await a.stelleUhr(a.jetzt + 10 * 60000);
    await a.js('takt()'); await a.ruhe();
    p('10 Minuten im Hintergrund, dann der Zeitgeber', 'sie holt keinen Stand, sie wartet weiter auf ihre Buchung', [a.hin.filter(x => x.auftrag === 'stand_holen').length, await a.js('WARTE?.name')], !a.hin.some(x => x.auftrag === 'stand_holen') && await a.js('WARTE?.name') === 'eintrag_anlegen');
    await a.befehl({ tu: 'rueckkehr' });
    p('dann die Rückkehr', 'das Blatt nach dem Buchen, einmal gebucht, nie die alte Rückfrage', [(await a.blatt()).slice(0, 50), (await neue(a)).length, await a.frage()], /^(Vergleich|Gespeichert)/.test(await a.blatt()) && !await a.frage() && (await neue(a)).length === 1);
  });

  await fall('Rückkehr beim Öffnen der Einstellungen', async () => {
    const a = await app({ umgebung: { lagen: ['mitteilungen_aus'] } });
    await a.befehl({ tu: 'gesendet', mit: 'AirDrop', aus_ende: false });      // sonst steht „Bitte Daten an Kevin senden“ oben, das zählt der Kern aus Swift selbst
    a.stoerung = { her: t => !antwortAuf(a, 'einstellungen_oeffnen')(t) };
    await a.k('iphone');
    a.stoerung = null;
    await a.befehl({ tu: 'rueckkehr' });
    p('nach der Rückkehr', 'einmal geöffnet, nicht mehr gesperrt', [a.hin.filter(x => x.auftrag === 'einstellungen_oeffnen').length, await a.js('SENDET')], a.hin.filter(x => x.auftrag === 'einstellungen_oeffnen').length === 1 && await a.js('SENDET') === null);
  });

  await fall('Neu laden an jeder Stelle', async () => {
    const weg = [['eintragen'], ['taste', '4'], ['taste', '5'], ['feld', 'dosis'], ['taste', '4'], ['zeit', 'eintrag'], ['vor', '+5'], ['zeitok'], ['fragen'], ['ja']];
    const ohne = await app({});
    const bilder = [];
    for (const [tu, w] of weg) { await ohne.k(tu, w); bilder.push(await ohne.text()); }
    const mit = await app({});
    for (const [i, [tu, w]] of weg.entries()) {
      await mit.k(tu, w);
      await mit.lade();
      const t = await mit.text();
      const soll = i ? bilder[i] : bilder[0].replace(/ Abbrechen Eintragen .*/, '');      // ein leeres Blatt ist zu
      p(`nach „${tu} ${w ?? ''}“ neu geladen`, soll.slice(-160), t.slice(-160), t === soll);
      if (!i) await mit.k('eintragen');
    }
    p('am Ende', 'einmal gebucht', (await neue(mit)).length, (await neue(mit)).length === 1);
  });

  await fall('Neu geladen zwischen „Ja“ und Antwort', async () => {
    for (const kam of [true, false]) {
      const a = await app({});
      await dosis(a);
      a.stoerung = { hin: x => kam || x.auftrag !== 'eintrag_anlegen', her: t => !antwortAuf(a, 'eintrag_anlegen')(t) };
      await a.k('ja');
      a.stoerung = null;
      await a.lade();
      p(`gebucht: ${kam}`, kam ? 'Vergleich' : 'dieselbe Rückfrage', (await a.blatt()).slice(0, 60) + ' | ' + (await a.frage()).slice(0, 60), kam ? /^Vergleich/.test(await a.blatt()) && !await a.frage() : /^4,0 IE schon abgegeben/.test(await a.frage()));
      if (!kam) await a.k('ja');
      p('Einträge', 'genau einer', (await neue(a)).length, (await neue(a)).length === 1);
    }
  });

  await fall('Veralteter Stand', async () => {
    const a = await app({});
    await dosis(a);
    // Der Kern hat inzwischen etwas geschrieben, die Seite weiß noch nichts davon
    await a.kernNur({ tu: 'empfange', text: JSON.stringify({ ...a.letzter('sichern'), auftrag: 'besonderer_tag', nummer: '0000FFFF-7A52-4C0B-9A57-0D1E5B7C2A11', basis: a.her.at(-1).stand, danach: { folge: 200, inhalt: null }, inhalt: { datum: '2027-02-02', besonders: true } }) });
    await a.k('ja');
    const b = GEBUCHT(a.hin);
    p('dieselbe Rückfrage', 'still noch einmal mit neuer Standnummer, sie merkt nichts', [b.map(x => x.basis), await a.blatt()], b.length === 2 && b[0].nummer === b[1].nummer && b[1].basis > b[0].basis && /^Vergleich/.test(await a.blatt()));
  });

  await fall('Veraltet, und die Rückfrage ist eine andere', async () => {
    const a = await app({});
    await dosis(a);
    const jetzt = a.letzter('sichern').jetzt;
    await a.kernNur({ tu: 'empfange', text: JSON.stringify({ bruecke: 1, auftrag: 'eintrag_anlegen', nummer: '0000FFFF-7A52-4C0B-9A57-0D1E5B7C2A11', jetzt, basis: a.her.at(-1).stand, danach: { folge: 1, inhalt: null }, inhalt: { id: '0000FFFE-7A52-4C0B-9A57-0D1E5B7C2A11', art: 'korrektur', zeit: jetzt, gramm: null, tempo: null, essen_abstand: null, gegen_unterzucker: false, dosis: 2, womit: 'pumpe', verzoegert: null } }) });
    await a.k('ja');
    p('neue Rückfrage', 'mit S5 und der zweiten Dosis, gebucht ist nichts', [await a.frage(), (await neue(a)).length], /Das hat sich gerade geändert\. Bitte lies es nochmal\./.test(await a.frage()) && /2,0 IE/.test(await a.frage()) && (await neue(a)).length === 0);
    await a.k('ja');
    p('danach „Ja“', 'gebucht', (await neue(a)).map(x => x.dosis), (await neue(a)).length === 1);
  });

  await fall('Dreimal veraltet', async () => {
    const a = await app({});
    await dosis(a);
    a.stoerung = { hin: async (x, text, app2) => {
      if (x.auftrag !== 'eintrag_anlegen') return true;
      const vorher = app2.her.at(-1), n = { ...vorher, laufend: vorher.laufend + 1, anlass: 'antwort', antwort: { nummer: x.nummer, auftrag: x.auftrag, ok: false, schon_gebucht: false, geschrieben: false, grund: 'veraltet', was: 'uhr', id: null } };
      app2.her.push(n); await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false;
    } };
    await a.k('ja');
    await a.ruhe();
    p('hört auf', 'drei Versuche, dann S4 mit „Nicht nochmal Insulin abgeben“, nie S5', [GEBUCHT(a.hin).length, await a.frage()], GEBUCHT(a.hin).length === 3 && /Geh zurück und prüf/.test(await a.frage()) && /Nicht nochmal Insulin abgeben/.test(await a.frage()) && a.hin.some(x => x.auftrag === 'fehler_melden' && /dreimal veraltet/.test(x.inhalt.text)));
  });

  await fall('Nummer schon vergeben', async () => {
    for (const [grund, was] of [['nummer_vergeben', '00000100-7A52-4C0B-9A57-0D1E5B7C2A11'], ['nummer_vergeben', null], ['gibt_es_nicht', 'id'], ['zu_alt', 'zeit'], ['zukunft', 'zeit'], ['feld', 'zeit'], ['falsche_phase', 'fertig']]) {
      const a = await app({});
      await dosis(a);
      a.stoerung = { hin: async (x, text, app2) => {
        if (x.auftrag !== 'eintrag_anlegen') return true;
        const vorher = app2.her.at(-1), n = { ...vorher, laufend: vorher.laufend + 1, anlass: 'antwort', antwort: { nummer: x.nummer, auftrag: x.auftrag, ok: false, schon_gebucht: false, geschrieben: false, grund, was, id: null } };
        app2.her.push(n); await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false;
      } };
      await a.k('ja');
      const t = await a.text(), f = await a.frage(), b = await a.blatt();
      const soll = { nummer_vergeben: was ? /Eintrag.*Das ist schon gespeichert\. Stimmt etwas nicht, tipp auf „Eintrag ändern“\./ : /Das ist schon gespeichert\./, gibt_es_nicht: /Das hat sich gerade geändert\. Bitte lies es nochmal\./, zu_alt: /^Nicht gespeichert Länger her\? Dann trag es nicht ein und schreib Kevin eine Notiz\. Zurück$/ }[grund] || /^Nicht gespeichert Geh zurück und prüf deine Angaben.*Nicht nochmal Insulin abgeben/;
      const wo = grund === 'nummer_vergeben' && was ? b : grund === 'nummer_vergeben' || grund === 'gibt_es_nicht' ? t : f;
      p(`${grund} ${was}`, String(soll), wo, soll.test(wo) && (grund !== 'gibt_es_nicht' || !b));
    }
  });

  await fall('Pause zu alt', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Pausiert'); await a.k('zeit', 'eintrag'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('fragen');
    a.stoerung = { hin: async (x, text, app2) => {
      if (x.auftrag !== 'pumpe_anlegen') return true;
      const vorher = app2.her.at(-1), n = { ...vorher, laufend: vorher.laufend + 1, anlass: 'antwort', antwort: { nummer: x.nummer, auftrag: x.auftrag, ok: false, schon_gebucht: false, geschrieben: false, grund: 'zu_alt', was: 'beginn', id: null } };
      app2.her.push(n); await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false;
    } };
    await a.k('ja');
    p('Pausiert', 'die Uhrzeitwahl steht auf 24 Stunden zurück, mit dem Satz dazu', await a.blatt(), /gestern 12:41/.test(await a.blatt()) && /Länger her\? Nimm diese Zeit und schreib Kevin eine Notiz dazu\./.test(await a.blatt()));
  });

  await fall('Stand passt nicht', async () => {
    const a = await app({});
    const gut = a.her.at(-1), schick = async n => { a.her.push(n); await a.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); await a.ruhe(); };
    const vorher = await a.text();
    for (const [was, mach] of [['heute ist ein anderer Tag', n => { n.uhr.heute = '2027-02-02'; }], ['Abstand passt nicht zur Zeitzone', n => { n.uhr.jetzt = n.uhr.jetzt.replace('+01:00', '+02:00'); }], ['Zeitzone doppelt', n => { n.uhr.zonen.push(n.uhr.zonen[0]); }], ['Kennung doppelt', n => { n.protokoll.pumpe[0].id = n.protokoll.eintraege[0].id; }], ['Zeitpunkt unlesbar', n => { n.protokoll.eintraege[0].zeit = 'gestern'; }]]) {
      const n = structuredClone(gut), davor = a.hin.length;
      n.laufend = a.her.at(-1).laufend + 1; n.zucker.wert = 199; n.anlass = 'minute'; n.antwort = null;
      mach(n);
      await schick(n);
      p(was, 'nicht gezeichnet, stand_holen mit passt_nicht, danach wieder ein guter Stand', [a.hin.slice(davor).map(x => x.auftrag + ' ' + (x.inhalt.warum ?? '')), (await a.text()).includes('199')], a.hin.slice(davor).some(x => x.auftrag === 'stand_holen' && x.inhalt.warum === 'passt_nicht') && !(await a.text()).includes('199') && await a.text() === vorher);
    }
  });

  await fall('Schon der erste Stand passt nicht', async () => {
    const a = await app({});
    let wie_oft = 0;
    a.stoerung = { her: async (t, app2) => { const n = JSON.parse(t); if (n.anlass !== 'laden' || wie_oft++ > 0) return true; n.uhr.heute = '2020-01-01'; await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false; } };
    const davor = a.hin.length;
    await a.lade();
    const laden = a.hin.slice(davor).filter(x => x.auftrag === 'laden');
    p('einmal schlecht, dann gut', 'dasselbe laden noch einmal, dann steht „Heute“ da', [laden.length, laden[0].nummer === laden[1]?.nummer, (await a.text()).slice(0, 60)], laden.length === 2 && laden[0].nummer === laden[1].nummer && /Heute/.test(await a.text()));
    a.stoerung = { her: async (t, app2) => { const n = JSON.parse(t); if (n.anlass !== 'laden') return true; n.uhr.heute = '2020-01-01'; await app2.js(`vomKern(${JSON.stringify(JSON.stringify(n))})`); return false; } };
    await a.lade();
    p('zweimal schlecht', 'gezeichnet mit ok nein, dann zeigt die Hülle die Notseite', a.letzter('gezeichnet').inhalt, a.letzter('gezeichnet').inhalt.ok === false);
  });

  await fall('Antwort auf das laden einer Seite davor', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45');
    const alt = a.her.find(n => n.anlass === 'laden');
    let zuerst = true;
    a.stoerung = { her: async (t, app2) => { const n = JSON.parse(t); if (n.anlass === 'laden' && zuerst) { zuerst = false; await app2.js(`vomKern(${JSON.stringify(JSON.stringify({ ...alt, laufend: n.laufend - 1 }))})`); app2.zwischen = await app2.js('BEREIT'); } return true; } };
    await a.lade();
    p('zuerst die fremde', 'übergangen, danach steht 45 g wieder da', [a.zwischen, (await a.blatt()).slice(0, 120)], a.zwischen === false && /45 g/.test(await a.blatt()));
  });

  await fall('Gesperrt, während die Seite lädt', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45');
    a.stoerung = { her: t => JSON.parse(t).anlass !== 'laden' };
    await a.lade();
    a.stoerung = null;
    p('Antwort im Hintergrund verloren', 'nichts da', await a.text(), await a.text() === '');
    await a.befehl({ tu: 'rueckkehr' });
    const laden = a.hin.filter(x => x.auftrag === 'laden').slice(-2);
    p('nach der Rückkehr', 'dasselbe laden, die Eingabe steht da', [laden[0].nummer === laden[1].nummer, (await a.blatt()).slice(0, 120)], laden[0].nummer === laden[1].nummer && /45 g/.test(await a.blatt()));
    await a.tipp('');
    await a.k('feld', 'dosis'); await a.tipp('7');
    // Kommt die erste Antwort doch noch, ist sie nur ein Stand
    await a.befehl({ tu: 'empfange', text: JSON.stringify(laden[1]) });
    p('zweite Antwort auf laden', 'das Getippte bleibt', (await a.blatt()).slice(0, 160), /45 g/.test(await a.blatt()) && /7 IE/.test(await a.blatt()));
  });

  await fall('Kein Stand lesbar', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45');
    await a.kernNur({ tu: 'gesperrt', dateien: ['protokoll.json'] });
    await a.kernNur({ tu: 'neustart' });
    await a.lade();
    p('gesperrt beim App-Start', 'Deine Einträge lassen sich gerade nicht lesen', (await a.text()).slice(0, 300), /Deine Einträge lassen sich gerade nicht lesen\. Lösch die App nicht, schreib Kevin\./.test(await a.text()) && await a.da('vorbereiten'));
    await a.kernNur({ tu: 'gesperrt', dateien: [] });
    const davor = a.hin.length;
    await a.befehl({ tu: 'minute' });
    p('wieder zu lesen', 'von vorn mit neuem laden, die Eingabe steht wieder da', [a.hin.slice(davor).map(x => x.auftrag), (await a.blatt()).slice(0, 100)], a.hin.slice(davor).some(x => x.auftrag === 'laden') && /45 g/.test(await a.blatt()));
  });

  await fall('Lange kein Stand', async () => {
    const a = await app({});
    await a.minuten(2, true);
    await a.js('takt()'); await a.ruhe();
    p('2 Minuten', 'sie holt keinen', a.hin.filter(x => x.auftrag === 'stand_holen').length, !a.hin.some(x => x.auftrag === 'stand_holen'));
    await a.minuten(2, true);
    let halt; a.stoerung = { her: t => { halt = t; return false; } };
    await a.js('takt()'); await a.ruhe();
    p('4 Minuten', 'sie holt einen und nimmt nichts an', [a.letzter('stand_holen')?.inhalt, await a.js('!!SENDET')], a.letzter('stand_holen')?.inhalt.warum === 'alt' && await a.js('!!SENDET'));
    a.stoerung = null; await a.zurSeite([halt]);
    p('Antwort da', 'wieder frei', await a.js('SENDET'), await a.js('SENDET') === null);
    await a.stelleUhr(Date.parse('2027-02-04T00:00:20+01:00'));
    await a.js('ZULETZT=Date.now()');
    await a.k('eintragen');
    p('nach Mitternacht getippt, ohne dass ein Stand kam', 'zuerst der neue Stand, der Tipp zählt nicht', [a.letzter('stand_holen').inhalt, await a.blatt()], a.letzter('stand_holen').inhalt.warum === 'tag' && !await a.blatt());
  });

  await fall('Über Mitternacht mit offener Rückfrage', async () => {
    const a = await app({});
    await dosis(a);
    await a.stelleUhr(Date.parse('2027-02-04T00:05:00+01:00'));
    await a.k('ja');
    p('„Ja“ am nächsten Tag', 'die neue Rückfrage nennt „gestern“, gebucht ist nichts', [await a.frage(), (await neue(a)).length], /gestern, 12:41 Uhr/.test(await a.frage()) && /Das hat sich gerade geändert/.test(await a.frage()) && (await neue(a)).length === 0);
    await a.k('ja');
    if (!(await neue(a)).length) await a.k('ja');
    const e = (await neue(a))[0];
    p('danach', 'gebucht mit der Uhrzeit von gestern, samt Sekunden', e?.zeit, e?.zeit === '2027-02-03T12:41:33.412+01:00');
  });

  await fall('Uhr zurückgestellt', async () => {
    const a = await app({});
    await a.stelleUhr(a.jetzt - 40 * 60000);
    a.stoerung = { her: () => false };      // es zählt, was sie mit dem alten Stand und ihrer eigenen Uhr zeigt
    await a.js('takt()'); await a.ruhe();
    const t = await a.text();
    p('Zucker aus der Zukunft', '„– –“, nie ein Alter unter 0', t.slice(0, 160), /– –/.test(t) && !/vor -|vor −/.test(t));
  });

  await fall('Uhr springt zurück, während die Knöpfe kurz taub sind', async () => {
    const a = await app({});
    await a.js('sperrBis=0;T.querySelector("[data-tu=eintragen]").click()');
    await a.stelleUhr(a.jetzt - 3600000);
    await a.befehl({ tu: 'minute' });
    await a.warte(600);
    await a.js('T.querySelector("[data-tu=taste][data-w=\\"7\\"]").click()'); await a.ruhe();
    p('0,6 Sekunden später getippt', 'die 7 steht da, die Knöpfe sind nicht eine Stunde lang taub', await a.js('S.kh'), await a.js('S.kh') === '7');
    await a.k('abbrechen'); await a.k('ja'); await a.k('notiz'); await a.js('T.querySelector("textarea").focus();document.activeElement.blur()');
    await a.stelleUhr(a.jetzt - 3600000); await a.befehl({ tu: 'zucker', zucker: { zustand: 'wert', wert: 188, pfeil: '→', wort: 'stabil' } }); await a.warte(600);
    p('nach einem Textfeld', 'neu gemalt', (await a.text()).slice(0, 80), /188/.test(await a.text()));
  });

  await fall('Fehler beim Zeichnen', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45');
    a.konsole.length = 0;
    // Ein einziges Mal geht das Malen schief
    await a.js(`(()=>{const f=Object.getOwnPropertyDescriptor(Element.prototype,"innerHTML");let n=0;Object.defineProperty(Element.prototype,"innerHTML",{configurable:true,get:f.get,set(v){if(!n++){Object.defineProperty(Element.prototype,"innerHTML",f);throw Error("geplatzt")}f.set.call(this,v)}});})()`);
    await a.js('sperrBis=0;T.querySelector("[data-tu=feld][data-w=dosis]").click()').catch(() => {});
    await a.ruhe();
    p('abgefangen', '„Heute“ mit „Deine letzte Änderung fehlt vielleicht.“, die Eingabe liegt beiseite', [a.hin.slice(-6).map(x => x.auftrag), (await a.text()).slice(0, 220)], a.hin.some(x => x.auftrag === 'sicherung_verwerfen' && x.inhalt.warum === 'zeichnen') && a.hin.some(x => x.auftrag === 'fehler_melden') && /Deine letzte Änderung fehlt vielleicht\. Schau im Verlauf nach\./.test(await a.text()) && !await a.blatt());
    const f = a.hin.find(x => x.auftrag === 'fehler_melden');
    p('Meldung', 'nur Art und Stelle, nicht der Text', f?.inhalt, !/geplatzt/.test(JSON.stringify(f)));
    a.konsole.length = 0; await a.js('probe.fehler.length=0');
  });

  await fall('Fehler beim Zeichnen, immer', async () => {
    const a = await app({});
    await a.js('Object.defineProperty(Element.prototype,"innerHTML",{configurable:true,get(){return ""},set(){throw Error("x")}});');
    await a.js('sperrBis=0;T.querySelector("[data-tu=eintragen]").click()').catch(() => {});
    await a.ruhe();
    p('scheitert auch „Heute“', 'gezeichnet mit ok nein', a.letzter('gezeichnet').inhalt, a.letzter('gezeichnet').inhalt.ok === false);
    a.konsole.length = 0; await a.js('probe.fehler.length=0');
  });
});
