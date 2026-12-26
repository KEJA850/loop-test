// Jeder Auftrag aus Abschnitt 3 an der echten Seite: Was sie tippt, muss genau so hinübergehen, und der Kern muss es annehmen
import { gruppe, GEBUCHT } from './gruppe.mjs';

const ID = n => `${n.toString(16).toUpperCase().padStart(8, '0')}-7A52-4C0B-9A57-0D1E5B7C2A11`;
await gruppe('Aufträge', async ({ p, app, fall }) => {
  const zahl = (a, n) => a.js(`ZAHL_ZU.get("${ID(n)}")`);
  // Der letzte Auftrag mit diesem Namen, und ob ihn der Kern angenommen hat
  const letzter = (a, name) => { const x = a.letzter(name); return { ...x, ok: a.her.find(n => n.antwort?.nummer === x?.nummer)?.antwort }; };
  const gleich = (was, x, soll) => p(was, JSON.stringify(soll), JSON.stringify(x?.inhalt), JSON.stringify(x?.inhalt) === JSON.stringify(soll) && x.ok?.ok === true && x.ok.geschrieben !== false);
  const eigen = x => ({ ...x, id: 'eigene' });
  const UUID = /^[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}$/;

  await fall('Verzögerter Bolus und abbrechen', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('62'); await a.k('feld', 'dosis'); await a.tipp('6'); await a.k('essen'); await a.k('tempo', 'langsam'); await a.k('essvor', '5'); await a.k('essvor', '5'); await a.k('essenok');
    await a.k('verz'); await a.tipp('3'); await a.k('feld', 'std'); await a.tipp('2'); await a.k('fragen'); await a.k('ja');
    const x = letzter(a, 'eintrag_anlegen');
    p('Kennung', 'neu, Großbuchstaben, Version 4', x.inhalt.id, UUID.test(x.inhalt.id) && UUID.test(x.nummer));
    gleich('verzögert, langsam, Essen 10 Minuten später', { ...x, inhalt: eigen(x.inhalt) }, { id: 'eigene', art: 'mahlzeit', zeit: '2027-02-03T12:41:33.412+01:00', gramm: 62, tempo: 'langsam', essen_abstand: 10, gegen_unterzucker: false, dosis: 6, womit: 'pumpe', verzoegert: { spaeter: 3, dauer_h: 2 } });
    await a.k('fertig');
    await a.minuten(60);
    await a.k('oeffne', await a.js(`ZAHL_ZU.get("${x.inhalt.id}")`)); await a.k('abbruch'); await a.tipp('4'); await a.k('zeit', 'abbruch'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('abbruchok');
    gleich('nach einer Stunde abgebrochen, 5 Minuten zurückgestellt', letzter(a, 'eintrag_abbrechen'), { id: x.inhalt.id, beim_oeffnen: { alte_staende: 0 }, abgebrochen: '2027-02-03T13:36:00.000+01:00', menge: 4 });
    await a.k('tab', 'verlauf');
    p('im Verlauf', '4,0 IE, abgebrochen', (await a.text()).slice(0, 300), /62 g ?12:41.*4,0 IE/.test(await a.text()));
  });

  await fall('Nur Essen gegen Unterzucker, Korrektur mit Pen, zurückgestellt', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.k('art', 'Nur Essen'); await a.tipp('15'); await a.k('hypo'); await a.k('fragen');
    gleich('Nur Essen', { ...letzter(a, 'eintrag_anlegen'), inhalt: eigen(letzter(a, 'eintrag_anlegen').inhalt) }, { id: 'eigene', art: 'nur_essen', zeit: '2027-02-03T12:41:33.412+01:00', gramm: 15, tempo: 'schnell', essen_abstand: null, gegen_unterzucker: true, dosis: null, womit: null, verzoegert: null });
    p('danach', '„Heute“ mit „Gespeichert: Nur Essen, 15 g.“', (await a.text()).slice(0, 80) + await a.js('S.meldung'), await a.js('S.meldung') === 'Gespeichert: Nur Essen, 15 g.' && !await a.blatt());
    await a.k('eintragen'); await a.k('art', 'Korrektur'); await a.tipp('1,5'); await a.k('zeit', 'eintrag'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('fragen'); await a.k('ja', 'pen');
    gleich('Korrektur', { ...letzter(a, 'eintrag_anlegen'), inhalt: eigen(letzter(a, 'eintrag_anlegen').inhalt) }, { id: 'eigene', art: 'korrektur', zeit: '2027-02-03T12:36:00.000+01:00', gramm: null, tempo: null, essen_abstand: null, gegen_unterzucker: false, dosis: 1.5, womit: 'pen', verzoegert: null });
  });

  await fall('Eintrag ändern', async () => {
    const a = await app({});
    const auf = async n => { await a.k('tab', 'verlauf'); await a.k('oeffne', await zahl(a, n)); await a.k('aendern'); };
    await auf(0x100);
    await a.k('fragen'); await a.k('ja');
    p('nichts geändert', 'kein Auftrag, „Nichts geändert.“', [GEBUCHT(a.hin).length, await a.js('S.meldung')], GEBUCHT(a.hin).length === 0 && await a.js('S.meldung') === 'Nichts geändert.');
    await auf(0x100); await a.k('feld', 'dosis'); await a.tipp('5'); await a.k('fragen'); await a.k('ja');
    gleich('nur die Dosis', letzter(a, 'eintrag_aendern'), { id: ID(0x100), beim_oeffnen: { alte_staende: 0 }, neu: { dosis: 5 }, angekuendigt: { vergleich_weg: false } });
    await auf(0x100); await a.k('zeit', 'eintrag'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('fragen'); await a.k('ja');
    gleich('Uhrzeit, zweiter alter Stand', letzter(a, 'eintrag_aendern'), { id: ID(0x100), beim_oeffnen: { alte_staende: 1 }, neu: { zeit: '2027-02-03T10:37:00.000+01:00' }, angekuendigt: { vergleich_weg: false } });
    await auf(0x100); await a.k('art', 'Nur Essen'); await a.k('fragen'); await a.k('ja');
    const x = letzter(a, 'eintrag_aendern');
    p('auf Nur Essen', 'die Essenszeit geht mit, 20 Minuten nach der Dosis', x.inhalt, x.inhalt.neu.art === 'nur_essen' && x.inhalt.neu.zeit === '2027-02-03T10:57:00.000+01:00' && !('dosis' in x.inhalt.neu) && x.ok.ok);
    await auf(0x102); await a.k('feld', 'kh'); await a.tipp('50'); await a.k('verz'); await a.tipp('1'); await a.k('feld', 'std'); await a.tipp('3'); await a.k('fragen'); await a.k('ja');
    gleich('Gramm und verzögert', letzter(a, 'eintrag_aendern'), { id: ID(0x102), beim_oeffnen: { alte_staende: 0 }, neu: { gramm: 50, verzoegert: { spaeter: 1, dauer_h: 3 } }, angekuendigt: { vergleich_weg: true } });
    await auf(0x102); await a.k('verz'); await a.k('fragen'); await a.k('ja');
    gleich('nicht mehr verzögert', letzter(a, 'eintrag_aendern'), { id: ID(0x102), beim_oeffnen: { alte_staende: 1 }, neu: { verzoegert: null }, angekuendigt: { vergleich_weg: false } });
  });

  await fall('Sekunden bleiben beim Wechsel auf Nur Essen', async () => {
    const a = await app({});
    const e = (await a.platte()).protokoll.eintraege.find(x => x.id === ID(0x100));
    await a.k('oeffne', await zahl(a, 0x100)); await a.k('aendern'); await a.k('art', 'Nur Essen'); await a.k('fragen'); await a.k('ja');
    p('unberührte Uhrzeit', e.essen_zeit, letzter(a, 'eintrag_aendern').inhalt.neu.zeit, letzter(a, 'eintrag_aendern').inhalt.neu.zeit === e.essen_zeit);
  });

  await fall('Löschen und bewerten', async () => {
    const a = await app({});
    await a.k('tab', 'verlauf'); await a.k('oeffne', await zahl(a, 0x103)); await a.k('note', 'zu wenig'); gleich('bewerten', letzter(a, 'bewerten'), { id: ID(0x103), note: 'zu wenig' });
    await a.k('note', 'zu wenig'); gleich('zurücknehmen', letzter(a, 'bewerten'), { id: ID(0x103), note: null });
    await a.k('loeschen'); await a.k('ja'); gleich('löschen', letzter(a, 'eintrag_loeschen'), { id: ID(0x103) });
    await a.k('oeffne', await zahl(a, 0x201)); await a.k('loeschen'); await a.k('ja'); gleich('Umstellung löschen', letzter(a, 'pumpe_loeschen'), { id: ID(0x201) });
    await a.k('oeffne', await zahl(a, 0x301)); await a.k('loeschen'); const f = await a.frage(); await a.k('ja');
    const x = letzter(a, 'fingertest_loeschen');
    p('Fingertest löschen', 'nennt die Einträge, die ihren Vergleich verlieren, und die Rückfrage nennt sie auch', [x.inhalt, f], x.ok.ok && (x.inhalt.angekuendigt.vergleich_weg.length > 0) === /keinen Vergleich mehr/.test(f));
  });

  await fall('Umstellung, Mahlzeit bleibt offen, läuft wieder', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4');
    const nummern = await a.js('structuredClone(S.teile)');
    await a.minuten(1);
    await a.k('art', 'Pumpe'); await a.k('pumpe', 'Pausiert'); await a.k('fragen'); await a.k('ja');
    const x = letzter(a, 'pumpe_anlegen');
    gleich('Pause', { ...x, inhalt: eigen(x.inhalt) }, { id: 'eigene', art: 'pausiert', beginn: '2027-02-03T12:42:33.412+01:00', dauer_h: null, rate: null, prozent: null });
    const d = x.danach.inhalt;
    p('danach', 'die Mahlzeit mit ihrer Nummer und Uhrzeit, der Pumpen-Teil neu und leer', [d.blatt, d.felder.kh, d.felder.dosis, d.zeiten], d.blatt === 'eintragen' && d.felder.kh === '45' && d.felder.dosis === '4' && d.zeiten.zeit === '2027-02-03T12:41:33.412+01:00' && d.teile[0].nummer === nummern.haupt.nummer && d.teile[1].id !== nummern.pumpe.id && d.teile[1].nummer !== x.nummer);
    p('Bildschirm', 'Pumpe notiert. Deine Mahlzeit ist noch nicht eingetragen.', await a.js('S.meldung'), /^Pumpe notiert\. Deine Mahlzeit/.test(await a.js('S.meldung')));
    await a.lade();
    p('nach einem Neustart', '45 g und 4 IE, die Pause steht einmal da', (await a.blatt()).slice(0, 160), /45 g.*4 IE/.test(await a.blatt()));
    await a.k('fragen'); await a.k('ja');
    p('Mahlzeit danach', 'mit ihrer alten Uhrzeit und Nummer', letzter(a, 'eintrag_anlegen').inhalt.zeit, letzter(a, 'eintrag_anlegen').inhalt.zeit === '2027-02-03T12:41:33.412+01:00' && letzter(a, 'eintrag_anlegen').nummer === nummern.haupt.nummer && letzter(a, 'eintrag_anlegen').ok.ok);
    await a.k('fertig'); await a.minuten(20);
    await a.k('laeuft'); await a.k('zeitok'); await a.k('ja');
    gleich('Läuft wieder, jetzt', letzter(a, 'pumpe_beenden'), { id: x.inhalt.id, ende: '2027-02-03T13:02:33.412+01:00' });
    await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Weniger'); await a.tipp('30'); await a.k('feld', 'dauer'); await a.tipp('2'); await a.k('fragen'); await a.k('ja');
    gleich('Weniger in Prozent', { ...letzter(a, 'pumpe_anlegen'), inhalt: eigen(letzter(a, 'pumpe_anlegen').inhalt) }, { id: 'eigene', art: 'weniger', beginn: '2027-02-03T13:02:33.412+01:00', dauer_h: 2, rate: null, prozent: 30 });
    await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Mehr'); await a.k('prozent'); await a.tipp('1,2'); await a.k('feld', 'dauer'); await a.tipp('1'); await a.k('zeit', 'eintrag'); await a.k('vor', '0'); await a.k('zeitok'); await a.k('fragen'); await a.k('ja');
    const m = letzter(a, 'pumpe_anlegen'); p('Mehr in IE je Stunde', 'rate 1,2, prozent null', m.inhalt, m.inhalt.rate === 1.2 && m.inhalt.prozent === null && m.ok.ok);
  });

  await fall('Fingertest', async () => {
    const a = await app({ umgebung: { zucker: { zustand: 'alt', letzter: { art: 'wert', wert: 122, zeit: '2027-02-03T12:10:33.412+01:00' } } } });
    p('alter Wert', '„– –“ und „Letzter Wert 122 vor 31 Min.“', (await a.text()).slice(0, 200), /– –/.test(await a.text()) && /Letzter Wert 122 vor 31 Min\./.test(await a.text()));
    await a.k('fingertest'); await a.tipp('115'); await a.k('zeit', 'eintrag'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('fingerok');
    gleich('Fingertest', { ...letzter(a, 'fingertest_anlegen'), inhalt: eigen(letzter(a, 'fingertest_anlegen').inhalt) }, { id: 'eigene', zeit: '2027-02-03T12:36:00.000+01:00', wert: 115 });
  });

  await fall('Werte, Insulin, Uhr der Pumpe', async () => {
    const a = await app({});
    await a.k('tab', 'einstellungen'); await a.k('werteblatt'); await a.k('wert', 'Kohlenhydrate zu Insulin'); await a.tipp('8'); await a.k('zeit', 'wert'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('wertspeichern'); await a.k('ja');
    gleich('Wert', letzter(a, 'wert_setzen'), { name: 'Kohlenhydrate zu Insulin', ab: '2027-02-03T11:41:00.000+01:00', zeilen: [['00:00', 8]], angekuendigt: { gilt_wieder: [] } });
    p('danach', 'Deine Werte', (await a.blatt()).slice(0, 80), /Deine Werte/.test(await a.blatt()));
    await a.k('wert', 'Korrekturbereich'); await a.tipp('105'); await a.k('feld', '1'); await a.tipp('115'); await a.k('zeileneu'); await a.tipp('110'); await a.k('feld', '3'); await a.tipp('120'); await a.k('zeit', 'wert'); await a.k('zeitok'); await a.k('wertspeichern'); await a.k('ja');
    const x = letzter(a, 'wert_setzen'); p('Korrekturbereich, zwei Zeilen, ab jetzt', '[["00:00",105,115],["06:00",110,120]]', x.inhalt, JSON.stringify(x.inhalt.zeilen) === '[["00:00",105,115],["06:00",110,120]]' && x.ok.ok && /T12:41:/.test(x.inhalt.ab));
    await a.k('blattzurueck'); await a.k('insulinblatt'); await a.k('insulin', 'Fiasp'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('ja');
    gleich('Insulin', letzter(a, 'insulin_setzen'), { name: 'Fiasp', ab: '2027-02-03T11:41:00.000+01:00' });
    await a.k('pumpenuhrblatt'); await a.k('pumpenuhr', 'nein'); await a.k('vor', '+60'); await a.k('zeitok'); p('fragt, seit wann', 'Seit wann ist das so?', (await a.blatt()).slice(0, 60), /Seit wann ist das so/.test(await a.blatt())); await a.k('vor', '+5'); await a.k('zeitok');
    const u = letzter(a, 'pumpenuhr_setzen'); p('Uhr der Pumpe, eine Stunde dahinter', 'abstand 0, ab 12:36, beantwortet jetzt, einstellungen', u.inhalt, u.inhalt.abstand === 0 && u.inhalt.weg === 'einstellungen' && u.inhalt.beantwortet === '2027-02-03T12:41:33.412+01:00' && /T/.test(u.inhalt.ab) && u.ok.ok);
    p('Fenster', '„Uhr an der Pumpe notiert“ oder „Notiert.“', [await a.frage(), await a.js('S.meldung')], /Notiert/.test(await a.js('S.meldung')));
    if (await a.frage()) { await a.lade(); p('Fenster nach Neustart', 'steht noch da', await a.frage(), /Verstanden/.test(await a.frage())); await a.k('ja'); }
  });

  await fall('Wert berichtigen, was davor wieder gilt', async () => {
    const a = await app({ lage: 'nachmittag' });
    await a.k('tab', 'einstellungen'); await a.k('werteblatt');
    const setze = async (v, zurueck) => { await a.k('wert', 'Kohlenhydrate zu Insulin'); await a.tipp(v); await a.k('zeit', 'wert'); for (const s of zurueck) await a.k('vor', s); await a.k('zeitok'); await a.k('wertspeichern'); const f = await a.frage(); await a.k('ja'); return [letzter(a, 'wert_setzen'), f]; };
    await setze('8', ['+60', '+60']);
    const [x, f] = await setze('8', ['+60']);
    p('derselbe Wert, eine Stunde später', 'die Rückfrage nennt, was wieder gilt, und genau das geht hinüber, Zeichen für Zeichen', [x.inhalt.angekuendigt, x.ok, f], /gilt dann wieder: 10 g/.test(f) && x.inhalt.angekuendigt.gilt_wieder.length === 1 && x.ok.ok);
    // Der falsche Stand begann bei „Jetzt“, also mit Sekunden
    await a.stelleUhr(a.jetzt + 17250);
    const [j] = await setze('9', []); await a.minuten(30);
    const [y, g] = await setze('9', ['+5', '+5']);
    p('begann bei „Jetzt“', `gilt wieder ab ${j.inhalt.ab}, mit Sekunden`, [y.inhalt.angekuendigt, y.ok, g], !/:00\.000/.test(j.inhalt.ab) && y.inhalt.angekuendigt.gilt_wieder[0]?.ab === j.inhalt.ab && y.ok.ok);
  });

  await fall('Notizen', async () => {
    const a = await app({});
    await a.k('notiz'); await a.k('notizart', 'sport'); await a.schreib('notiztext', '  Laufen am See '); await a.k('zeit', 'eintrag'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('zeit', 'notizende'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('notizok');
    const x = letzter(a, 'notiz_anlegen');
    p('Notiz mit Art, Beginn und Ende', 'Text ohne Leerzeichen am Rand, eigene Kennung für den Umstand', x.inhalt, x.inhalt.text === 'Laufen am See' && x.inhalt.zeit === '2027-02-03T11:41:00.000+01:00' && x.inhalt.umstand.art === 'sport' && x.inhalt.umstand.ende === '2027-02-03T12:36:00.000+01:00' && x.inhalt.umstand.id !== x.inhalt.id && x.ok.ok);
    await a.k('tab', 'daten'); await a.k('notizoeffne', await zahl(a, 0x401)); await a.k('zeit', 'notizende'); await a.k('zeitok'); await a.k('notizok');
    const y = letzter(a, 'notiz_aendern');
    p('erstes Ende nachgetragen', 'nur der Umstand, beim_oeffnen wie auf der Platte', y.inhalt, Object.keys(y.inhalt.neu).join() === 'umstand' && y.inhalt.beim_oeffnen.beginn === '2027-02-02T17:00:00.000+01:00' && y.ok.ok);
    await a.k('notizoeffne', await zahl(a, 0x402)); await a.schreib('notiztext', 'Die Kurve war weg, jetzt wieder da'); await a.k('notizok');
    gleich('nur der Text', letzter(a, 'notiz_aendern'), { id: ID(0x402), beim_oeffnen: { text: 'Die Kurve war kurz weg.', art: null, beginn: '2027-02-03T07:25:02.100+01:00', ende: null }, neu: { text: 'Die Kurve war weg, jetzt wieder da' } });
    await a.k('notizoeffne', await zahl(a, 0x402)); await a.k('notizweg'); await a.k('ja');
    gleich('löschen', letzter(a, 'notiz_loeschen'), { id: ID(0x402) });
    await a.k('notiz'); await a.k('arten'); await a.k('artzeigen', 'periode');
    p('Art ausblenden', '{"art":"periode","zeigen":false}', letzter(a, 'notizart_zeigen').inhalt, JSON.stringify(letzter(a, 'notizart_zeigen').inhalt) === '{"art":"periode","zeigen":false}' && await a.js('W.artenWeg.join()') === 'periode' && /Auswahl/.test(await a.blatt()));
    await a.k('artzeigen', 'periode');
    p('wieder einblenden', 'zeigen: true', letzter(a, 'notizart_zeigen').inhalt, letzter(a, 'notizart_zeigen').inhalt.zeigen === true && await a.js('W.artenWeg.length') === 0);
  });

  await fall('Lieblingsessen', async () => {
    const a = await app({});
    await a.k('eintragen'); await a.tipp('52'); await a.k('essen'); await a.k('favneu'); await a.schreib('favname', ' Müsli ');
    const s = a.letzter('sichern').inhalt.inhalt;
    p('gesichert', 'vier Teile: haupt, pumpe, lieblingsessen', s.teile.map(t => t.teil), s.teile.map(t => t.teil).join() === 'haupt,pumpe,lieblingsessen' && s.blatt === 'fav');
    await a.lade(); p('nach Neustart', 'das Blatt mit dem Namen', (await a.blatt()).slice(0, 120) + await a.js('S.favname'), await a.js('S.favname') === ' Müsli ');
    await a.k('favok');
    const x = letzter(a, 'lieblingsessen_setzen'); p('speichern', 'Name ohne Rand, 52 g', x.inhalt, x.inhalt.name === 'Müsli' && x.inhalt.gramm === 52 && x.inhalt.tempo === 'normal' && x.ok.ok);
    await a.k('favliste'); await a.k('favoeffne', await a.js('W.fav[0].id')); await a.k('favtempo', 'langsam'); await a.k('favok');
    p('ändern', 'dieselbe Kennung', letzter(a, 'lieblingsessen_setzen').inhalt, letzter(a, 'lieblingsessen_setzen').inhalt.id === x.inhalt.id && letzter(a, 'lieblingsessen_setzen').inhalt.tempo === 'langsam');
    await a.k('favnehmen', await a.js('W.fav[0].id')); p('nehmen', '52 g, langsam', [await a.js('S.kh'), await a.js('S.tempo')], await a.js('S.kh') === '52' && await a.js('S.tempo') === 'langsam');
    await a.k('essen'); await a.k('favliste'); await a.k('favoeffne', await a.js('W.fav[0].id')); await a.k('favweg'); await a.k('ja');
    p('löschen', x.inhalt.id, letzter(a, 'lieblingsessen_loeschen').inhalt, letzter(a, 'lieblingsessen_loeschen').inhalt.id === x.inhalt.id && await a.js('W.fav.length') === 0);
  });

  await fall('Tag, Hinweis, Aussehen, iPhone', async () => {
    const a = await app({ lage: 'aenderung_fehlt' });
    p('Hinweis', 'Deine letzte Änderung fehlt vielleicht.', (await a.text()).slice(0, 160), /Deine letzte Änderung fehlt vielleicht/.test(await a.text()));
    await a.k('hinweisweg'); gleich('Verstanden', letzter(a, 'hinweis_weg'), { hinweis: 'aenderung_fehlt' });
    p('danach', 'weg', (await a.text()).slice(0, 100), !/Änderung fehlt/.test(await a.text()));
    await a.k('tab', 'verlauf'); await a.k('besonders', '2027-02-02'); gleich('Besonderer Tag', letzter(a, 'besonderer_tag'), { datum: '2027-02-02', besonders: true });
    await a.k('besonders', '2027-02-02'); gleich('wieder weg', letzter(a, 'besonderer_tag'), { datum: '2027-02-02', besonders: false });
    await a.k('tab', 'einstellungen'); await a.k('aussehen'); await a.k('modus', 'dunkel');
    p('dunkel', 'aussehen_setzen, die Seite färbt sich', [letzter(a, 'aussehen_setzen').inhalt, await a.js('T.className')], JSON.stringify(letzter(a, 'aussehen_setzen').inhalt) === '{"modus":"dunkel"}' && /dunkel/.test(await a.js('T.className')));
    await a.k('design', 'zitrone'); p('Zitrone', 'Klasse d-zitrone', await a.js('T.className'), /d-zitrone/.test(await a.js('T.className')));
    await a.k('aussen'); p('Live-Anzeige aus', '{"aussen":false}', letzter(a, 'aussehen_setzen').inhalt, letzter(a, 'aussehen_setzen').inhalt.aussen === false);
    const n = a.hin.length; await a.send('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-color-scheme', value: 'dark' }] }); await a.ruhe();
    p('das iPhone ist jetzt dunkel', 'die Seite merkt es', await a.js('nacht.matches'), await a.js('nacht.matches') === true);
    p('das iPhone selbst wechselt', 'geht nicht hinüber', a.hin.slice(n).map(x => x.auftrag), !a.hin.slice(n).some(x => x.auftrag === 'aussehen_setzen'));
    await a.kernNur({ tu: 'scheitert', datei: 'eigenes.json', mal: 1 }); await a.k('design', 'klar'); p('lässt sich nicht speichern', 'dieselbe Frage', await a.frage(), /^Nicht gespeichert/.test(await a.frage())); await a.lade(); p('und neu geladen', 'sie steht noch da', await a.frage(), /^Nicht gespeichert/.test(await a.frage())); await a.k('ja'); p('nochmal', 'd-klar', await a.js('T.className'), /d-klar/.test(await a.js('T.className')) && !await a.frage());
  });

  await fall('Neue Uhrzeit am iPhone', async () => {
    const a = await app({ lage: 'sommerzeit' });
    p('Hinweis', 'Neue Uhrzeit am iPhone', (await a.text()).slice(0, 120), /Neue Uhrzeit am iPhone/.test(await a.text()));
    await a.k('pumpenuhr', 'nein'); p('Pumpe zeigt noch die alte', 'eine Stunde weniger als das iPhone', (await a.blatt()).slice(0, 120), await a.js('S.vor') === 60);
    await a.k('zeitok');
    const u = letzter(a, 'pumpenuhr_setzen');
    p('andere', 'abstand 60, ab null, hinweis', u.inhalt, u.inhalt.abstand === 60 && u.inhalt.ab === null && u.inhalt.weg === 'hinweis' && u.ok.ok);
    p('Hinweis', 'weg', (await a.text()).slice(0, 100), !/Neue Uhrzeit am iPhone/.test(await a.text()));
    const b = await app({ lage: 'sommerzeit' });
    await b.k('pumpenuhr', 'ja'); await b.k('zeitok');
    const v = letzter(b, 'pumpenuhr_setzen'); p('Ja, dieselbe, umgestellt jetzt', 'abstand 120, ab mit Uhrzeit, hinweis', v.inhalt, v.inhalt.abstand === 120 && typeof v.inhalt.ab === 'string' && v.inhalt.weg === 'hinweis' && v.ok.ok);
    const c = await app({ lage: 'uhr_heimreise' });
    await c.k('pumpenuhr', 'ja'); const x = letzter(c, 'pumpenuhr_setzen');
    p('Ja, dieselbe, und sie passt schon', 'gleich gespeichert, kein Blatt, „Notiert.“', [x?.inhalt, await c.blatt(), await c.js('S.meldung')], x?.inhalt.ab === null && x.inhalt.weg === 'hinweis' && !await c.blatt() && await c.js('S.meldung') === 'Notiert.');
  });

  await fall('Senden, Suche, Foto, Testende', async () => {
    const a = await app({});
    const ereignis = e => a.befehl({ tu: 'schicke', anlass: 'ereignis', ereignis: e });
    await a.k('tab', 'daten'); await a.k('vorbereiten');
    p('Vorbereiten', 'teilen, „Datei wird vorbereitet“', [letzter(a, 'teilen').inhalt, (await a.blatt()).slice(0, 80)], JSON.stringify(letzter(a, 'teilen').inhalt) === '{"was":"daten","aus_ende":false}' && await a.js('S.blatt') === 'laden');
    await a.k('zu'); p('abbrechen', 'teilen_abbrechen', letzter(a, 'teilen_abbrechen')?.inhalt, !!letzter(a, 'teilen_abbrechen')?.nummer && !await a.blatt());
    for (const [e, satz] of [[{ ergebnis: 'nur_gesichert', mit: null }, 'Nur auf deinem iPhone gespeichert, Kevin hat sie noch nicht.'], [{ ergebnis: 'anderes_ziel', mit: null }, 'Bitte per AirDrop oder Nachrichten schicken.'], [{ ergebnis: 'gesendet', mit: 'AirDrop' }, 'An AirDrop übergeben.'], [{ ergebnis: 'abgebrochen', mit: null }, '']]) {
      await a.k('vorbereiten'); await ereignis({ art: 'teilen', ergebnis: 'menue_offen', mit: null }); p('Menü offen', 'kein Blatt darunter', await a.blatt(), !await a.blatt());
      await a.js('S.meldung=""');
      if (e.ergebnis === 'gesendet') await a.befehl({ tu: 'gesendet', mit: e.mit, aus_ende: false }); else await ereignis({ art: 'teilen', ...e });
      p(e.ergebnis, satz, await a.js('S.meldung'), await a.js('S.meldung') === satz);
    }
    await a.k('vorbereiten'); await ereignis({ art: 'teilen', ergebnis: 'kaputt', mit: null }); p('kaputt', 'Hat nicht geklappt', (await a.text()).slice(-300), /Hat nicht geklappt/.test(await a.text()));
    await a.k(await a.da('zu') ? 'zu' : 'fertig');
    await a.k('testende'); await a.k('vorbereiten'); p('aus „Test beenden“', 'aus_ende ja', letzter(a, 'teilen').inhalt, letzter(a, 'teilen').inhalt.aus_ende === true);
    await ereignis({ art: 'teilen', ergebnis: 'menue_offen', mit: null }); await a.befehl({ tu: 'gesendet', mit: 'AirDrop', aus_ende: true });
    p('gesendet', 'Schritt 2, wieder „Test beenden“', (await a.blatt()).slice(0, 160), await a.js('S.blatt') === 'testende' && await a.js('W.ende') === 1);
    await a.k('bestaetigt'); await a.k('ja');
    p('Kevin hat bestätigt', 'kevin_bestaetigt, danach ein sichern', a.hin.slice(-4).map(x => x.auftrag), letzter(a, 'kevin_bestaetigt').ok.ok && a.hin.slice(a.hin.findIndex(x => x.auftrag === 'kevin_bestaetigt')).some(x => x.auftrag === 'sichern') && await a.js('W.ende') === 2);
    await a.k(await a.js('[...T.querySelectorAll(".blatt button")].find(b=>b.innerText==="Schließen").dataset.tu'));
    await a.k('tab', 'einstellungen'); await a.k('verbinden'); await a.kernNur({ tu: 'umgebung', werte: { suche_seit: a.jetzt, zucker: { zustand: 'alt', letzter: { art: 'hoch', wert: null, zeit: '2027-02-03T12:20:00.000+01:00' } } } }); await a.k('suchen');
    p('Neu suchen', 'Suche läuft', (await a.blatt()).slice(0, 200), await a.js('S.suche') === true && !!letzter(a, 'sensor_suchen').nummer);
    await a.minuten(16); await ereignis({ art: 'sensor', ergebnis: 'nicht_gefunden', erst: false });
    p('nach 15 Minuten', 'Kein Sensor gefunden, Nochmal suchen', (await a.blatt()).slice(0, 200), /Kein Sensor gefunden/.test(await a.blatt()) && /Nochmal suchen/.test(await a.blatt()));
    await a.befehl({ tu: 'zucker', zucker: { zustand: 'wert', wert: 130, pfeil: '→', wort: 'stabil' } }); p('doch ein Wert', 'nicht mehr „Kein Sensor gefunden“', (await a.blatt()).slice(0, 160), !/Kein Sensor gefunden/.test(await a.blatt()));
    await ereignis({ art: 'sensor', ergebnis: 'verbunden', erst: false }); p('verbunden', 'Dexcom G7 verbunden., Blatt zu', [await a.js('S.meldung'), await a.blatt()], await a.js('S.meldung') === 'Dexcom G7 verbunden.' && !await a.blatt());
    await a.k('aussehen'); await a.k('bildwahl'); p('Foto', 'foto_waehlen', !!letzter(a, 'foto_waehlen').nummer, !!letzter(a, 'foto_waehlen').nummer);
    await ereignis({ art: 'foto', ergebnis: 'geht_nicht' }); p('geht nicht', 'Dieses Bild lässt sich hier nicht öffnen.', await a.js('S.meldung'), await a.js('S.meldung') === 'Dieses Bild lässt sich hier nicht öffnen.');
  });

  await fall('Einrichtung', async () => {
    const a = await app({ leer: true });
    p('erster Start', 'Willkommen', (await a.blatt()).slice(0, 80), /Willkommen/.test(await a.blatt()));
    await a.k('schritt'); gleich('Schritt 2', letzter(a, 'einrichtung_setzen'), { schritt: 2 });
    await a.k('insulin', await a.js('[...T.querySelectorAll("[data-tu=insulin]")].at(-1).dataset.w')); p('Meins steht nicht hier', '{"insulin":null}', letzter(a, 'einrichtung_setzen').inhalt, JSON.stringify(letzter(a, 'einrichtung_setzen').inhalt) === '{"insulin":null}' && letzter(a, 'einrichtung_setzen').ok.ok);
    p('Weiter', 'gesperrt, der Haken bleibt', [await a.da('schritt'), await a.js('S.insulin')], !await a.da('schritt') && /^Meins/.test(await a.js('S.insulin')));
    await a.befehl({ tu: 'minute' }); p('neue Minute', 'der Haken bleibt', await a.js('S.insulin'), /^Meins/.test(await a.js('S.insulin')));
    await a.k('insulin', 'Lyumjev'); gleich('Insulin', letzter(a, 'einrichtung_setzen'), { insulin: 'Lyumjev' });
    await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 }); await a.k('schritt'); p('Schritt lässt sich nicht speichern', 'Nicht gespeichert', await a.frage(), /^Nicht gespeichert/.test(await a.frage()));
    await a.lade(); p('nach Neustart', 'Schritt 2 mit Lyumjev', [await a.js('S.schritt'), await a.js('S.insulin')], await a.js('S.schritt') === 2 && await a.js('S.insulin') === 'Lyumjev');
    await a.k('schritt');
    const werte = { Basalrate: '0,8', 'Kohlenhydrate zu Insulin': '10', Korrekturfaktor: '45', Sicherheitsgrenze: '80', 'Maximaler Bolus': '10', 'Maximale Basalrate': '3' };
    for (const [n, v] of Object.entries(werte)) { await a.k('wert', n); await a.tipp(v); await a.k('wertspeichern'); }
    gleich('letzter Wert', letzter(a, 'einrichtung_setzen'), { wert: { name: 'Maximale Basalrate', zeilen: [['00:00', 3]] } });
    await a.k('wert', 'Basalrate'); await a.tipp('0,9'); await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 }); await a.k('wertspeichern'); await a.lade();
    p('Wert lässt sich nicht speichern, neu geladen', 'das Fenster steht noch da, der Wert auch', [await a.frage(), await a.js('S.zeilen')], /^Nicht gespeichert/.test(await a.frage()) && await a.js('S.zeilen[0][1]') === '0,9');
    await a.k('ja'); p('Nochmal speichern', 'gespeichert, wieder in der Einrichtung', [letzter(a, 'einrichtung_setzen').inhalt, (await a.blatt()).slice(0, 60)], JSON.stringify(letzter(a, 'einrichtung_setzen').inhalt) === '{"wert":{"name":"Basalrate","zeilen":[["00:00",0.9]]}}' && /Deine Werte/.test(await a.blatt()));
    await a.k('wert', 'Korrekturbereich'); await a.tipp('100'); await a.k('feld', '1'); await a.tipp('110'); await a.lade(); p('mitten im Wert neu geladen', '100 und 110 stehen da', (await a.blatt()).slice(0, 160), /100/.test(await a.blatt()) && /110/.test(await a.blatt())); await a.k('wertspeichern');
    gleich('Korrekturbereich', letzter(a, 'einrichtung_setzen'), { wert: { name: 'Korrekturbereich', zeilen: [['00:00', 100, 110]] } });
    await a.k('pumpenuhrblatt'); await a.k('pumpenuhr', 'nein'); await a.k('vor', '+5'); await a.k('zeitok'); gleich('Pumpenuhr', letzter(a, 'einrichtung_setzen'), { pumpenuhr: 55 });
    await a.k('pumpenuhrblatt'); await a.k('pumpenuhr', 'ja'); gleich('doch dieselbe', letzter(a, 'einrichtung_setzen'), { pumpenuhr: 60 });
    await a.k('schritt'); await a.k('schrittzurueck'); gleich('zurück', letzter(a, 'einrichtung_setzen'), { schritt: 3 }); await a.k('schritt');
    await a.k('schritt'); gleich('fertig', letzter(a, 'einrichtung_fertig'), {});
    p('danach', 'Sensor verbinden, der Test läuft', [(await a.blatt()).slice(0, 80), (await a.platte()).protokoll.test_beginn], /Sensor/.test(await a.blatt()) && !!(await a.platte()).protokoll.test_beginn);
    await a.k('fertig'); p('„Heute“', 'Noch keine Einträge', (await a.text()).slice(0, 200), /Heute/.test(await a.text()));
  });
});
