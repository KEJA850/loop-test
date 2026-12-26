// Läuft in der PC-Seite und schreibt jeden Klick mit, samt dem Text danach. Ändert eine Prüfung W, S oder die Uhr von Hand, beginnt ein neuer Weg
// Jeder Weg fängt mit einem Protokoll an, wie es auf der Platte stünde. Damit lässt er sich über die Brücke nachspielen (nachspielen.mjs)
window.AUFNAHME = (() => {
  const wege = [], warum = {};
  let weg = null, merk = '';
  const ID = n => `${n.toString(16).toUpperCase().padStart(8, '0')}-7A52-4C0B-9A57-0D1E5B7C2A11`;
  const zp = m => iso(m).replace(/(:\d\d)([+-]\d\d:\d\d)$/, '$1.000$2');
  const lange = s => s.replace(/(T\d\d:\d\d:\d\d)([+-]\d\d:\d\d)/, '$1.000$2');
  // Was eine Prüfung von außen geändert haben könnte. Meldung und das Aufdecken laufen mit der Zeit, die zählen nicht
  const zustand = () => { const { meldung, offen, ...s } = S; return JSON.stringify([{ ...W, offen: null }, s, JETZT, NULLPUNKT, TESTBEGINN, ZONEN, [...FEST], RECHENZEIT, A.design, WARTET.length]); };
  const text = () => { const t = T.cloneNode(true); t.querySelectorAll('.status, .strich').forEach(e => e.remove()); t.querySelectorAll('textarea').forEach(e => { e.textContent = ''; }); return t.textContent.replace(/[\s\u200b]+/g, ' ').trim(); };
  const LAGEN = ['bluetooth_aus', 'bluetooth_verboten', 'uhr_falsch', 'aenderung_fehlt', 'uhr_neu', 'laeuft_bald_ab', 'zucker_steigt', 'senden', 'update', 'mitteilungen_aus', 'lernt'];
  const NICHT = ['unklar', 'langsam', 'doppelt', 'abgelehnt', 'nacht', 'rechnet', 'abgleich', 'unlesbar', 'export', 'nichtda', 'leer', 'lernt', 'keinsensor'];
  const loop = e => e.loop == null ? null : { ie: e.loop, ie_genau: e.loop, begrenzt: !!e.gekappt, null_grund: e.loop ? null : e.null0 || 'tief', berechnet: zp(e.berechnet ?? e.eingabe ?? e.zeit), zucker: e.finger ? null : 120, zucker_zeit: e.finger ? null : zp((e.eingabe ?? e.zeit) - 2), insulin_aktiv: 1, essen_aktiv: 0,
    fingertest: (f => f ? [zp(f.zeit), f.wert] : null)(e.finger && [...W.eintraege, ...W.geloescht].find(x => x.id === e.finger)), fingertest_id: e.finger && [...W.eintraege, ...W.geloescht].some(x => x.id === e.finger) ? ID(e.finger) : null };
  const eintragP = e => {
    const x = { id: ID(e.id), art: { Mahlzeit: 'mahlzeit', Korrektur: 'korrektur', 'Nur Essen': 'nur_essen' }[e.typ], zeit: zp(e.zeit), eingabe: zp(e.eingabe ?? e.zeit), gramm: e.g ?? null, essen_zeit: e.g ? zp(e.zeit + (e.essvor || 0)) : null, tempo: e.g ? e.tempo || 'normal' : null,
      gegen_unterzucker: !!e.hypo, dosis: e.du ?? null, womit: e.du ? (e.pen ? 'pen' : 'pumpe') : null,
      verzoegert: e.verz ? { spaeter: e.spaeter, dauer_h: e.std, abgebrochen: e.abbruch ? zp(e.zeit + Math.round(e.std * 60)) : null, geplant: e.geplant ? { dosis: e.geplant[0], spaeter: e.geplant[1], dauer_h: e.geplant[2] } : null } : null,
      vergleich: e.du == null ? null : e.loop != null ? 'da' : 'keiner', loop: loop(e), ohne_vergleich: e.du != null && e.loop == null ? e.grund || 'unklar' : null, loop_fehler: null, bewertungen: e.loop != null && e.note ? [{ zeit: zp(e.zeit), note: e.note }] : [], geloescht: e.geloescht == null ? null : zp(e.geloescht) };
    // Von den alten Ständen braucht die Brücke nur die Zahl und die Uhrzeit, für die Loops Zahl galt
    const alt = e.frueher?.length ? e.frueher.map(f => ({ bis: lange(f.bis), stand: { ...x, zeit: zp(e.loopZeit ?? e.zeit), essen_zeit: e.g ? zp((e.loopZeit ?? e.zeit) + (e.essvor || 0)) : null, geloescht: null } })) : [];
    return { ...x, frueher: alt };
  };
  const pumpeP = e => ({ id: ID(e.id), art: e.art.toLowerCase(), beginn: zp(e.zeit), ende: e.bis == null ? null : zp(e.bis), ende_eingabe: e.endeEingabe == null ? null : zp(e.endeEingabe), geplant: e.art === 'Pausiert' ? null : zp(e.geplant ?? e.bis), rate: e.rate ?? (e.prozent == null && e.art !== 'Pausiert' ? lies(e.text) : null), prozent: e.prozent ?? null, eingabe: zp(e.eingabe ?? e.zeit), geloescht: e.geloescht == null ? null : zp(e.geloescht) });
  const zahl = v => typeof v === 'string' ? lies(v) : v;
  const zeilenP = (n, zl) => istBereich(n) ? paare(zl).map(([a, b]) => [uhrzeit(a[0]), zahl(a[1]), zahl(b[1])]) : zl.map(x => [uhrzeit(x[0]), zahl(x[1])]);
  const staendeP = (alt, jetzt, f) => staende(alt, jetzt).map(({ wert, ab, eingabe }, i) => ({ ...f(wert), ab: lange(ab), eingabe: lange(eingabe), nur: i ? !!alt[i - 1].nur : false }));
  const start0 = () => {
    if (S.blatt || S.frage || S.nochmal) return 'Blatt offen';
    if (NICHT.includes(W.lage)) return 'Lage ' + W.lage;
    if (SENDET || WARTET.length || RECHENZEIT !== 0) return 'Loop rechnet';
    if (FEST.size || ZONEN.length > 1 || ZONEN[0].abstaende.length > 1 || abstandUm(JETZT) !== 60) return 'Zeitzone';
    if (Object.keys(W.werte).length !== 7) return 'Werte fehlen';
    if (W.eintraege.some(e => e.vergleich === 'rechnet')) return 'Loop rechnet';
    if (typeof T.dataset.probe === 'string') return 'Probe';
    const alle = [...W.eintraege, ...W.geloescht].sort((a, b) => (a.eingabe ?? a.zeit) - (b.eingabe ?? b.zeit) || a.id - b.id), tb = zp(TESTBEGINN), q = ZUCKER();
    const art = l => l == null ? null : typeof l.wert === 'number' ? { art: 'wert', wert: l.wert, zeit: zp(l.zeit) } : { art: String(l.wert).toLowerCase(), wert: null, zeit: zp(l.zeit) };
    const sofort = ['wert', 'tief', 'hoch'].includes(q.zustand);
    return {
      jetzt: (NULLPUNKT + JETZT) * 60000, ansicht: S.ansicht, lage: W.lage,
      protokoll: {
        format: 1, stand: 412, geschrieben: zp(JETZT), test_beginn: tb, einrichtung: null,
        eintraege: alle.filter(e => ['Mahlzeit', 'Korrektur', 'Nur Essen'].includes(e.typ)).map(eintragP), pumpe: alle.filter(e => e.typ === 'Pumpe').map(pumpeP), fingertests: alle.filter(e => e.typ === 'Zucker').map(e => ({ id: ID(e.id), zeit: zp(e.zeit), wert: e.wert, eingabe: zp(e.eingabe ?? e.zeit), geloescht: e.geloescht == null ? null : zp(e.geloescht) })),
        werte: Object.keys(WDEF).flatMap(n => staendeP(W.werteAlt[n] || [], W.werte[n], w => ({ name: n, zeilen: zeilenP(n, w) }))), insulin: staendeP(W.insulinAlt, W.insulin, name => ({ name })), pumpenuhr: staendeP(W.uhrAlt, W.pumpenuhr.abstand, abstand => ({ abstand })),
        umstaende: W.umstaende.map(u => ({ id: ID(u.id), art: u.art, beginn: zp(u.beginn), ende: u.ende == null ? null : zp(u.ende), eingabe: zp(u.eingabe ?? u.beginn), geloescht: u.geloescht == null ? null : zp(u.geloescht) })),
        notizen: W.notizen.map(n => ({ id: ID(n.id), zeit: zp(n.zeit), eingabe: zp(n.zeit), seite: n.seite, text: n.text, zucker: n.zucker || 'kein Wert', umstand: n.umstand == null ? null : ID(n.umstand), geaendert: null, geloescht: null })),
        tage: Object.keys(W.besonders).filter(t => W.besonders[t]).sort().map(datum => ({ datum, besonders: true })), zeitzonen: [{ ab: tb, zone: 'Europe/Zurich' }],
        merker: { uhr_antwort: { um: tb, iphone_abstand: IST('uhr_neu') ? 0 : 60, vom_hinweis: false, nachgefragt: false }, aenderung_fehlt: IST('aenderung_fehlt') ? zp(JETZT) : null }, gebucht: [], rest: { folge: 118, inhalt: null }
      },
      eigenes: { format: 1, lieblingsessen: W.fav.map(f => ({ id: ID(f.id + 0x1000), name: f.n, gramm: f.g, tempo: f.t })), arten_weg: [...W.artenWeg], aussehen: { design: A.design, modus: A.modus, aussen: A.aussen, bild: null } },
      zusatz: {
        alt: W.eintraege.filter(e => e.id <= 10).map(e => ID(e.id)),
        zucker: { zustand: q.zustand, wert: q.zustand === 'wert' ? q.wert : null, pfeil: q.zustand === 'wert' ? q.pfeil : null, wort: q.zustand === 'wert' ? q.wort : null, zeit: sofort ? zp(q.zeit) : null, letzter: sofort ? null : art(q.letzter) },
        kurve: KURVE().map(([m, v]) => [zp(m), v]), sensor: !!W.sensor, erster: q.erster == null ? null : zp(q.erster), lagen: LAGEN.filter(l => IST(l)), laeuft_ab: '2027-03-23', wirkt: W.lage !== 'abgleich' && !W.wirkt, wirkt_fest: W.wirkt || null, faellt: faellt(), sicher: jetztWert('Sicherheitsgrenze'),
        geteilt: W.geteilt == null ? null : zp(W.geteilt), notizen_neu: W.notizen.filter(n => n.neu && !n.gesendet).map(n => ID(n.id)), notizen_frueher: W.notizen.filter(n => n.neu && n.gesendet).map(n => ID(n.id)), ende: W.ende, tage: ANGABE().tage, zuckerwerte: ANGABE().zuckerwerte
      },
      text: text(), schritte: []
    };
  };
  const schliesse = () => { if (weg?.schritte.length) wege.push(weg); weg = null; };
  const beginne = () => { schliesse(); try { const x = start0(); if (typeof x === 'string') warum[x] = (warum[x] || 0) + 1; else weg = x; } catch (e) { warum[String(e).slice(0, 80)] = (warum[String(e).slice(0, 80)] || 0) + 1; } };
  // Nur am PC, oder es hängt am iPhone und nicht an der Brücke
  const ENDE = ['raus', 'sperren', 'rein', 'insel', 'gesendet', 'aussen', 'modus', 'design', 'bildwahl', 'bildweg', 'iphone', 'suchen', 'vorbereiten', 'zu', 'verbinden', 'schritt', 'schrittzurueck'];
  document.addEventListener('click', e => {
    const b = T.contains(e.target) && e.target.closest('[data-tu]');
    if (!b || b.disabled || SENDET || performance.now() < sperrBis) return;      // dieser Klick tut nichts
    if (merk !== zustand()) beginne();
    if (!weg) return;
    if (ENDE.includes(b.dataset.tu)) { schliesse(); return; }
    weg.tut = { tu: b.dataset.tu, w: b.dataset.w ?? null, stelle: [...T.querySelectorAll(`[data-tu="${b.dataset.tu}"]`)].indexOf(b) };
  }, true);
  T.addEventListener('click', () => { if (weg?.tut) { weg.schritte.push({ ...weg.tut, text: text(), meldung: S.meldung }); weg.tut = null; } merk = zustand(); });
  document.addEventListener('input', e => { if (T.contains(e.target) && merk !== zustand()) beginne(); }, true);
  T.addEventListener('input', e => { if (weg) weg.schritte.push({ feld: e.target.dataset.eingabe, wert: e.target.value, text: text(), meldung: S.meldung }); merk = zustand(); });
  return { hol: () => { schliesse(); return { wege, warum }; } };
})();
