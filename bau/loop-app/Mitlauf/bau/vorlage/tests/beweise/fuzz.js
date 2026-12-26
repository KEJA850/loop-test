// läuft in der Seite. FUZZ = {seed, klicks} wird vorher gesetzt
(() => {
const { seed, klicks } = window.FUZZ; let x = seed >>> 0 || 1;
const zuf = () => { x ^= x << 13; x >>>= 0; x ^= x >>> 17; x ^= x << 5; x >>>= 0; return x / 4294967296; }, wahl = a => a[Math.floor(zuf() * a.length)];
// Uhr von Hand: Wartezeiten laufen, wenn der Klicker es will
let warte = []; window.setTimeout = f => { warte.push(f); return warte.length; }; const ablaufen = () => { const w = warte; warte = []; w.forEach(f => f()); };
const funde = {}, spur = [], merke = (regel, info) => { const f = funde[regel] ||= { n: 0, info: String(info).slice(0, 500), spur: spur.slice(-14).join(' > ') }; f.n++; };
window.addEventListener('error', e => merke('Fehler in der Konsole', e.message + ' ' + (e.error?.stack || '').slice(0, 300)));
const sichtbar = b => { if (b.disabled || b.closest('[inert]') || !b.getClientRects().length) return false; b.scrollIntoView({ block: 'center' }); const r = b.getBoundingClientRect(), h = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); return !!h && (h === b || b.contains(h)); };
const knoepfe = () => [...T.querySelectorAll('[data-tu]')].filter(b => !b.disabled && !b.closest('[inert]') && b.getClientRects().length);
const nn = v => z(v), text = () => T.innerText.replace(/\s+/g, ' ');
const gezaehlt = {};
function klick(b) { sperrBis = 0; spur.push(b.dataset.tu + (b.dataset.w ? ':' + b.dataset.w : '')); gezaehlt[b.dataset.tu] = (gezaehlt[b.dataset.tu] || 0) + 1; b.click(); }
function regeln() {
  const t = text(), html = T.innerHTML;
  const anders = typeof wieNeu === 'function' && !faellig ? wieNeu() : ''; if (anders) merke('Bild ist nicht wie neu gemalt', anders);
  if (/undefined|NaN|\[object|Infinity|\bnull\b/.test(t)) merke('undefined/NaN im Text', (t.match(/.{40}(undefined|NaN|\[object|Infinity|\bnull\b).{40}/) || [t.slice(0, 200)])[0]);
  if (/undefined|NaN|\[object|Infinity/.test(html)) merke('undefined/NaN in Attributen', (html.match(/.{80}(undefined|NaN|\[object|Infinity).{40}/) || [''])[0]);
  const lauf = W.eintraege.filter(e => e.typ === 'Pumpe' && ende(e) > JETZT); if (lauf.length > 1) merke('mehr als eine laufende Pumpenänderung', JSON.stringify(lauf));
  const p = W.eintraege.filter(e => e.typ === 'Pumpe').map(e => ({ v: abs(e), b: Math.min(ende(e), 1e9), n: name(e) + ' ' + spanne(e) })).sort((a, b) => a.v - b.v || a.b - b.b);
  for (let i = 1; i < p.length; i++) if (p[i].v < p[i - 1].b) merke('zwei Pumpenänderungen überlappen sich', p[i - 1].n + ' | ' + p[i].n);
  if (new Set(W.eintraege.map(e => e.id)).size !== W.eintraege.length) merke('doppelte ID', '');
  for (const e of W.eintraege) { const j = JSON.stringify(e);
    if (e.typ === 'Pumpe') { if (e.bis != null && e.bis < abs(e)) merke('Pumpe endet vor Beginn', j); continue; }
    if (abs(e) > JETZT) merke('Eintrag in der Zukunft', j);
    if (e.typ === 'Zucker') { if (!(e.wert >= 10 && e.wert <= 600 && Number.isInteger(e.wert))) merke('Fingertest unmöglich', j); if (e.du != null || e.g != null || e.loop != null || e.note) merke('Fingertest mit Dosis', j); continue; }
    if (e.id > 10 && e.g != null && !TEMPO[e.tempo]) merke('Essen ohne Tempo', j); if (e.essvor && (e.typ !== 'Mahlzeit' || Math.abs(e.essvor) > 60)) merke('Essenszeit unmöglich', j);
    if (e.du != null && (!(e.du > 0) || !schritt05(e.du))) merke('Dosis unmöglich', j);
    if (e.verz && e.spaeter > e.du) merke('später > ganz', j); if (e.verz && !e.abbruch && (e.std > 8 || e.std < .5 || !halbe(e.std))) merke('verzögerte Dauer unmöglich', j);
    if (e.verz && e.loop != null) merke('Vergleich trotz verzögert', j); if (e.note && !bewertbar(e)) merke('Note ohne Vergleich', j);
    if (e.verz && e.pen) merke('Pen und verzögert', j);
    if (e.typ !== 'Nur Essen' && e.hypo) merke('hypo bei Dosis', j); if (e.g > 250) merke('über 250 g', j);
    if (e.loop == null && e.typ !== 'Nur Essen' && !GRUND[e.grund] && e.vergleich !== 'rechnet') merke('kein Vergleich ohne Grund', j);
    if (e.vergleich === 'rechnet' && (e.grund || e.loop != null || e.note || W.lage !== 'rechnet' && !W.offen && RECHENZEIT === 0 && !window.WARRECHNET)) merke('rechnet noch, aber schon mit Zahl, Grund oder Note', j);
    if (W.lage === 'rechnet') window.WARRECHNET = true;
    if (e.loop == null && e.grund === 'verz' && !e.verz) merke('Grund verzögert, aber nicht verzögert', j);
    if (e.id > 10 && e.loop != null && !W.sensor && !W.hatFinger) merke('Vergleich ohne Sensor', j);
  }
  // Loops Zahl vor dem Speichern
  if (S.blatt === 'eintragen' || S.blatt === 'zeit' || (S.frage && S.frage.tu === 'dosis')) { const b = T.querySelector('.blatt'), f = T.querySelector('.frage'); for (const el of [b, f]) if (el && [...el.querySelectorAll('.loop')].some(l => /\d/.test(l.textContent))) merke('Loops Zahl vor dem Speichern', el.innerText.slice(0, 200)); if (/Loop hätte/.test((b?.innerText || '') + (f?.innerText || ''))) merke('Loops Zahl vor dem Speichern', ''); }
  if (W.lage === 'unlesbar' && !S.blatt && !['home', 'sperre'].includes(S.ansicht)) { if (!/Deine Einträge lassen sich gerade nicht lesen/.test(t) || T.querySelector('.tabs, [data-tu=eintragen]')) merke('Nicht lesbar: mehr als der Satz', t.slice(0, 200)); return; }
  if (S.ansicht === 'heute' && !S.blatt) { const i = T.querySelector('.inhalt'); if (/Loop hätte|Loop \d/.test(i.innerText) || i.querySelector('.loop')) merke('Loops Zahl auf Heute', i.innerText.slice(0, 300));
    const iob = (W.lage === 'leer' ? 0 : 2.1) + W.eintraege.filter(e => e.id > 10 && abs(e) > JETZT - 240).reduce((s, e) => s + (e.du || 0), 0), zeigt = i.querySelector('.aktiv b').innerText.replace(/\s/g, ' '); const soll = W.lage === 'abgleich' || W.eintraege.some(e => e.vergleich === 'rechnet') ? '–' : nn(iob) + ' IE'; if (zeigt !== soll) merke('Insulinsumme falsch', zeigt + ' statt ' + soll); }
  if (S.ansicht === 'verlauf' && !S.blatt) { const n = W.eintraege.filter(e => e.loop != null && !e.gekappt && !e.note).length, k = [...T.querySelectorAll('.bewerten')].filter(b => b.innerText === 'Jetzt bewerten').length; if (n !== k) merke('Zähler Bewertung', n + '/' + k); const m = t.match(/(\d+) (Eintrag wartet|Einträge warten)/); if ((m ? +m[1] : 0) !== n) merke('Zähler Bewertung Text', t.slice(0, 200)); if (T.querySelectorAll('.liste button').length !== W.eintraege.length) merke('Eintrag fehlt im Verlauf', T.querySelectorAll('.liste button').length + '/' + W.eintraege.length); }
  if (S.ansicht === 'daten' && !S.blatt) { if (!t.includes('Deine Einträge ' + W.eintraege.length + ' ')) merke('Zähler Einträge', t.slice(0, 200)); if (!t.includes(`Bewertungen ${W.eintraege.filter(e => e.note).length} von ${W.eintraege.filter(e => e.loop != null && !e.gekappt).length}`)) merke('Zähler Bewertungen', t.slice(0, 200)); }
  for (const f of W.fav) if (!f.n.trim() || !(f.g > 0 && f.g <= 250) || !TEMPO[f.t]) merke('Lieblingsessen unmöglich', JSON.stringify(f));
  const kb = W.werte['Korrekturbereich']; if (kb && (kb.length % 2 || kb[0][0] !== 0 || paare(kb).some(([a, b], i, p) => a[0] !== b[0] || lies(a[1]) > lies(b[1]) || (i && p[i - 1][0][0] >= a[0])))) merke('Korrekturbereich durcheinander', JSON.stringify(kb));
  if (new Set(W.notizen.map(n => n.id)).size !== W.notizen.length || W.notizen.some(n => !n.text.trim() && (!umstandVon(n) || umstandVon(n).art === 'eigene') || !n.seite || abs(n) > JETZT || !notizDatei().includes(n.text))) merke('Notiz unmöglich', JSON.stringify(W.notizen)); for (const n of W.notizen) { const u = umstandVon(n); if (n.umstand && (!u || u.geloescht != null || u.beginn !== abs(n))) merke('Notiz und Umstand passen nicht zusammen', JSON.stringify([n, u])); }
  if (W.umstaende.some(u => !ARTEN[u.art] || u.beginn > JETZT || u.ende != null && (!mitEnde(u.art) || u.ende <= u.beginn || u.ende > JETZT)) || W.umstaende.filter(u => u.geloescht == null).length !== W.notizen.filter(n => n.umstand).length || new Set(W.umstaende.map(u => u.id)).size !== W.umstaende.length) merke('Umstand unmöglich', JSON.stringify(W.umstaende));
  if (T.querySelector('.blatt img, .inhalt img')) merke('Text wird als Code gelesen', '');
  for (const e of W.eintraege) if (e.finger && e.loop != null && !eintrag(e.finger)) merke('Vergleich ohne seinen Fingertest', JSON.stringify(e)); if (W.pumpenuhr.seit != null && W.pumpenuhr.seit > JETZT) merke('Pumpenuhr in der Zukunft', ''); if (S.blatt === 'testende' && W.ende && W.endeStand !== endeStand()) merke('Testende zählt Neues nicht', '');
  if (T.querySelectorAll('.wichtig').length > 1) merke('mehrere Hinweise', t.slice(0, 200));
  if (W.ende === 2 && !W.warKevin) merke('App löschen ohne Bestätigung', ''); if (S.blatt === 'testende' && W.ende < 2 && !/Lösch die App noch nicht/.test(t)) merke('Warnung vor Löschen fehlt', t.slice(0, 200));
  if (S.blatt && !S.frage && !knoepfe().length) merke('Bildschirm ohne Knopf', schluessel());
  if (T.querySelector('.blatt') && !T.querySelector('.blatt .test')) merke('Testhinweis fehlt', schluessel());
}
const rest = () => JSON.stringify([W.besonders, W.pumpenuhr, W.uhrAlt, W.insulin, W.insulinAlt]);
function geprueft(b) { // Klick mit Vorher-nachher-Vergleich
  const v = { lage: W.lage, rest: rest(), n: W.eintraege.length, ids: W.eintraege.map(e => e.id), kopie: JSON.stringify(W.eintraege), f: S.frage?.tu, titel: S.frage?.titel, ft: S.frage?.text.replace(/<br>/g, ' ').replace(/<[^>]*>/g, ''), s: { ...S }, blatt: S.blatt, werte: JSON.stringify(W.werte), nz: W.notizen.length, nt: JSON.stringify(W.notizen.map(n => [n.id, n.text])), um: JSON.stringify(W.umstaende) }, tu = b.dataset.tu, w = b.dataset.w;
  if (tu === 'fingerok') W.hatFinger = true; if (tu === 'ja' && v.f === 'bestaetigt') W.warKevin = true;
  klick(b);
  const d = W.eintraege.length - v.n, neu = W.eintraege.filter(e => !v.ids.includes(e.id));
  const nd = W.notizen.length - v.nz, fehl1 = v.lage === 'fehler' && !v.s.nochmal, nt1 = tu === 'ja' && v.f === 'nochmal' ? v.s.frage.tun[0] : tu, nsoll = fehl1 ? 0 : nt1 === 'notizok' && !v.s.notizid ? 1 : tu === 'ja' && v.f === 'notizweg' ? -1 : 0; if (nd !== nsoll) merke('falsche Zahl Notizen', `${tu} ${v.f} ${nd} statt ${nsoll}`); if (nsoll === 0 && nt1 !== 'notizok' && JSON.stringify(W.notizen.map(n => [n.id, n.text])) !== v.nt) merke('Notiz ändert sich von selbst', tu); if (tu === 'abbrechen' && v.blatt === 'notiz' && (v.s.notiztext.trim() !== v.s.notizalt || !v.s.notizid && v.s.notizart) && !S.frage) merke('Notiz still verworfen', v.s.notiztext + v.s.notizart);
  for (const u of JSON.parse(v.um)) { const x = W.umstaende.find(x => x.id === u.id); if (!x && !['ja'].includes(tu) || x && (x.art !== u.art || x.beginn !== u.beginn || u.ende != null && x.ende !== u.ende || u.geloescht != null && x.geloescht == null)) merke('Umstand still geändert', JSON.stringify([u, x])); }
  let soll = 0;
  if (tu === 'ja' && v.f === 'dosis') { const fehl = W.lage === 'fehler' && !v.s.nochmal; soll = fehl ? 0 : 1; if (!fehl && neu.length === 1) { const e = neu[0]; if (v.titel !== 'Nicht gespeichert') { if (!v.titel.includes(nn(e.du) + ' IE')) merke('gespeicherte Dosis anders als gefragt', v.titel + JSON.stringify(e)); if (!v.ft.includes(uhr(abs(e)))) merke('gespeicherte Zeit anders als gefragt', v.ft + JSON.stringify(e)); if (e.g && !v.ft.includes(e.g + ' g')) merke('Gramm anders als gefragt', v.ft); if (e.tempo && e.tempo !== 'normal' && !v.ft.includes('Essen wirkt ' + e.tempo)) merke('Tempo anders als gefragt', v.ft); if (e.essvor && !v.ft.includes(Math.abs(e.essvor) + ' Min. ' + (e.essvor > 0 ? 'nach' : 'vor'))) merke('Essenszeit anders als gefragt', v.ft); if (!!e.pen !== (w === 'pen')) merke('Pen falsch', JSON.stringify(e)); }
      if (v.s.kh && lies(v.s.kh) && e.g == null && v.titel !== 'Nicht gespeichert' && !/werden nicht gespeichert/.test(v.ft)) merke('getippte Gramm still verworfen', `${v.titel} | getippt ${v.s.kh} g | ${JSON.stringify(e)}`);
      if (v.s.pumpe && v.titel !== 'Nicht gespeichert' && !/noch nicht notiert/.test(v.ft)) merke('getippte Pumpenänderung still verworfen', `${v.titel} | getippt ${v.s.pumpe} ${v.s.rate} | ${v.ft}`);
      const kurz = JSON.parse(v.kopie).filter(o => o.du && Math.abs(abs(o) - abs(e)) <= 30), summe = kurz.reduce((s, o) => s + o.du, 0); if (kurz.length > 1 && v.titel !== 'Nicht gespeichert' && !v.ft.includes(nn(summe) + ' IE')) merke('Warnung nennt nur eine von mehreren Dosen', v.ft + ' | wirklich ' + kurz.map(o => uhr(abs(o)) + ' ' + nn(o.du)).join(', '));
      if (e.loop != null && !(S.blatt === 'vergleich')) merke('kein Vergleich nach Dosis', ''); } }
  else if (tu === 'ja' && v.f === 'pumpe') soll = 1; else if (tu === 'ja' && v.f === 'nuressen') soll = 1; else if (tu === 'ja' && v.f === 'loeschen') soll = -1; else if (tu === 'fragen' && v.s.art === 'Nur Essen' && !v.s.aendern && !S.frage) soll = 1; else if (nt1 === 'fingerok') soll = fehl1 ? 0 : 1;
  if (tu === 'ja' && W.lage === 'fehler' && !v.s.nochmal && ['dosis', 'nuressen', 'aendern', 'loeschen', 'pumpe', 'laeuft', 'insulin', 'wert'].includes(v.f)) { soll = 0; const nichts = v.f === 'aendern' && S.meldung === 'Nichts geändert.'; if (!nichts && S.frage?.titel !== 'Nicht gespeichert' || JSON.stringify(W.eintraege) !== v.kopie || JSON.stringify(W.werte) !== v.werte) merke('Speichern scheitert, aber die App sagt es nicht', v.f); }
  { const still = v.lage === 'fehler' && !v.s.nochmal && !/^(Eingabe|Notiz|Änderung) verwerfen/.test(v.titel || ''), anders = JSON.stringify(W.eintraege) !== v.kopie || JSON.stringify(W.werte) !== v.werte || JSON.stringify(W.notizen.map(n => [n.id, n.text])) !== v.nt || v.rest !== rest(); if (still && anders) merke('Gespeichert, obwohl Speichern scheitern soll', tu + ':' + w + ' ' + v.f); }
  if (d !== soll) merke('falsche Zahl Einträge gespeichert', `${tu} ${v.f} ${d} statt ${soll}`);
  if (!(tu === 'ja' || (tu === 'fragen' && soll === 1) || tu === 'note' || tu === 'abbruchok' || tu === 'fingerok') && JSON.stringify(W.eintraege) !== v.kopie) merke('Einträge ändern sich ohne Bestätigung', tu);
  if (tu === 'ja' && v.f === 'aendern' && v.titel !== 'Nicht gespeichert' && S.frage?.titel !== 'Nicht gespeichert') { const e = eintrag(v.s.aendern); if (!v.ft.includes(zeitVon(abs(e)) + ' Uhr')) merke('geänderte Zeit anders als gefragt', v.ft + ' | gespeichert ' + zeitVon(abs(e))); if (e.du && !v.ft.includes(nn(e.du) + ' IE')) merke('geänderte Dosis anders als gefragt', v.ft); }
  if (tu === 'ja' && v.f === 'loeschen') { const weg = JSON.parse(v.kopie).find(e => !W.eintraege.some(y => y.id === e.id)); if (weg?.typ === 'Pumpe') { /* Folge siehe eigener Test */ } }
  if (tu === 'ja' && v.f === 'pumpe' && !S.frage && S.blatt === 'eintragen' && (v.s.davor?.vor ?? v.s.vor) !== S.vor) merke('Uhrzeit der Mahlzeit springt nach Pumpe auf jetzt', `${v.s.vor} -> ${S.vor}`);
  if (tu === 'aendern') { const q = knoepfe().find(b => b.dataset.tu === 'fragen'); if (!q) merke('unveränderter Eintrag lässt sich nicht wieder speichern', JSON.stringify(eintrag(S.aendern)) + ' | ' + text().match(/Noch offen: .{0,60}/)?.[0]); }
  if (tu === 'ja' && v.f === 'aendern' && eingaben(v.s) === v.s.stand) { const a = JSON.parse(v.kopie).find(e => e.id === v.s.aendern), n = JSON.parse(JSON.stringify(eintrag(v.s.aendern))); if (a.g != null) a.tempo ??= 'normal'; if (n.g != null) n.tempo ??= 'normal'; for (const k of new Set([...Object.keys(a), ...Object.keys(n)])) if (k !== 'loopZeit' && JSON.stringify(a[k] ?? null) !== JSON.stringify(n[k] ?? null) && !(!a[k] && !n[k])) merke('Speichern ohne Änderung ändert ' + k, JSON.stringify(a) + ' -> ' + JSON.stringify(n)); }
  if (tu === 'ja' && v.f === 'pumpe') { const alt = JSON.parse(v.kopie).find(e => e.typ === 'Pumpe' && (e.bis == null || e.bis > JETZT) && laufend()?.id !== e.id); if (alt) window.BEENDET = { neu: neu[0]?.id, alt }; }
  if (tu === 'ja' && v.f === 'loeschen' && window.BEENDET && window.BEENDET.neu === v.s.id) { const o = eintrag(window.BEENDET.alt.id); if (o && ende(o) <= JETZT && window.BEENDET.alt.bis == null && !pumpen().some(x => x !== o && abs(x) >= abs(o))) merke('Pumpeneintrag gelöscht, vorheriger bleibt beendet', JSON.stringify(window.BEENDET.alt) + ' -> ' + JSON.stringify(o)); window.BEENDET = null; }
  if (tu === 'zeitzurueck' && S.vor !== (v.s.vorAlt ?? 0) && !(S.vor === 0 && unberuehrt(S))) merke('Zeit abbrechen setzt nicht zurück', '');
  if (tu === 'tab' && S.ansicht !== w) merke('Reiter falsch', w);
}
const RAUS = ['nein', 'zeitzurueck', 'abbrechen', 'blattzurueck', 'essenzurueck', 'zuessen', 'fertig', 'zu', 'rein', 'schritt'];
function hinaus() { // aus jedem Bildschirm muss man ohne Speichern herauskommen
  for (let i = 0; i < 12; i++) { if (!S.blatt && !S.frage && !['home', 'sperre'].includes(S.ansicht)) return true; if (S.blatt === 'einrichten') return true; const k = knoepfe(); if (['weg', 'zurueck', 'favzurueck'].includes(S.frage?.tu)) { klick(k.find(b => b.dataset.tu === 'ja')); continue; } const b = RAUS.map(r => k.find(b => b.dataset.tu === r)).find(Boolean); if (!b || !sichtbar(b)) { merke('kein Ausweg', schluessel()); return false; } klick(b); }
  merke('kein Ausweg nach 12 Klicks', schluessel()); return false;
}
let gemacht = 0; const lagen = [...LAGE.options].map(o => o.value).filter(l => !['langsam', 'doppelt', 'abgelehnt', 'nacht'].includes(l) && (!window.LAGEN_FEST || !['luecke', 'unlesbar'].includes(l))), gewicht = { taste: 6, tab: .6, raus: .3, design: .3, modus: .3, bildweg: .2, bildwahl: 0, aussehen: .3, eintragen: 3, fragen: 5, ja: 5, abbrechen: .7, nein: .7, schritt: 6, gesendet: 1, loeschen: .8, zeitzurueck: .5, blattzurueck: .5, wertspeichern: 5, oeffne: 1.5, werteblatt: .6, insulin: 1.2 }; if (!window.LAGEN_FEST) Object.assign(gewicht, { arten: .4, artzeigen: .4, notizart: 2.5, notizok: 4, notizoeffne: 3 });      // für die Datendatei kommen die Notizen extra dazu
while (gemacht < klicks) {
  if (gemacht % (/sprung/.test(window.FUZZ.profil) ? 25 : /tief/.test(window.FUZZ.profil) ? 400 : 120) === 0) { if (zuf() < .5) { LAGE.value = wahl(lagen); spur.push('LAGE:' + LAGE.value); LAGE.dispatchEvent(new Event('change')); } else { const i = Math.floor(zuf() * SPRUNG.length); spur.push('SPRUNG:' + SPRUNG[i][0]); document.querySelector(`#sprung [data-i="${i}"]`).click(); } regeln(); }
  if (zuf() < .12) ablaufen();
  if (S.blatt === 'notiz' && !S.frage && zuf() < .4) { const e = T.querySelector('textarea'); e.value = wahl(['', ' \n ', 'Kurve weg', '<img src=x> & "4 IE"\nZeile 2']); spur.push('NOTIZ:' + e.value); e.dispatchEvent(new Event('input', { bubbles: true })); }
  if (S.blatt === 'fav' && !S.frage && zuf() < .3) { const e = T.querySelector('[data-eingabe=favname]'); e.value = wahl(['', '  ', 'Brot', '<img src=x>', 'Äpfel & "Nüsse"']); spur.push('NAME:' + e.value); e.dispatchEvent(new Event('input', { bubbles: true })); }
  const k = knoepfe(), gruppen = [...new Set(k.map(b => b.dataset.tu))].filter(g => (gewicht[g] ?? 1) > 0); if (!gruppen.length) { merke('kein Knopf', schluessel()); LAGE.dispatchEvent(new Event('change')); continue; }
  if (/tief/.test(window.FUZZ.profil)) Object.assign(gewicht, { taste: 3, pumpe: 6, verz: 3, abbruch: 12, abbruchok: 12, laeuft: 8, aendern: 6, zeitok: 4, eintragen: 5, art: 3, abbrechen: .25, zu: 3, werteblatt: .2, wert: .3, insulin: .3, vorbereiten: .2, feld: 2 });
  let r = zuf() * gruppen.reduce((s, g) => s + (gewicht[g] ?? 1), 0), g = gruppen[0]; for (const y of gruppen) { r -= gewicht[y] ?? 1; if (r <= 0) { g = y; break; } }
  const b = wahl(k.filter(b => b.dataset.tu === g)); if (!sichtbar(b)) { if (S.meldung) ablaufen(); else merke('Knopf da, aber verdeckt', g + ' bei ' + schluessel()); gemacht++; continue; }
  geprueft(b); gemacht++; regeln();
  if (zuf() < .01) hinaus();
  // Profil mit „uhr“: Zwischen zwei Klicks vergeht Zeit, auch über Mitternacht und bei offenem Blatt
  // … und manchmal reist sie: andere Zeitzone, gespeicherte Zeiten behalten ihre Uhrzeit
  if (/uhr/.test(window.FUZZ.profil) && zuf() < .008) { const o = wahl([60, 0, -300, 540]); if (o !== abstandUm(JETZT, null)) { const alle = [...W.eintraege.flatMap(e => [e.zeit, e.bis]), ...W.notizen.map(n => n.zeit), ...W.umstaende.flatMap(u => [u.beginn, u.ende])].filter(Number.isFinite), davor = alle.map(t => uhr(t)); alle.forEach(t => FEST.set(t, abstandUm(t, null))); spur.push('REISE:' + o); uhrGeht(JETZT + 90); zoneNeu([{ zone: 'x' + o, abstaende: [{ ab: -Infinity, abstand: o }] }, ...ZONEN.filter(z => z.zone !== 'x' + o)]); zeichneBald(); alle.forEach((t, i) => { if (uhr(t) !== davor[i]) merke('Reise ändert eine gespeicherte Uhrzeit', davor[i] + ' wird ' + uhr(t)); }); regeln(); } }
  if (/uhr/.test(window.FUZZ.profil) && zuf() < .04) { const d = wahl([1, 4, 16, 45, 200, 700]); spur.push('UHR:+' + d); uhrGeht(JETZT + d); zeichneBald(); regeln(); }
}
return { gemacht, gezaehlt, funde, eintraege: W.eintraege.length };
})()
