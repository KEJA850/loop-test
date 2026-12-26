window.meine = merke => {
  const t = T.innerText.replace(/\s+/g, ' ');
  if (S.blatt && !S.frage && T.querySelector('.tasten')) { const an = [...T.querySelectorAll('.blatt .rumpf .feld[aria-pressed=true]')]; if (an.length !== 1) merke('Tasten ohne sichtbares Feld: ' + S.blatt + '/' + (S.art || '') + (S.aendern ? '/aendern' : '') + (eintrag(S.aendern)?.abbruch ? '/abbruch' : ''), 'feld ' + S.feld + ' | ' + T.querySelector('.blatt').innerText.replace(/\s+/g, ' ').slice(0, 300)); }
  if (S.frage) { const f = S.frage.text.replace(/<br>/g, ' / ').replace(/<[^>]*>/g, ''), l = laufend(), knopf = p => p === l || (p.art !== 'Pausiert' && p.endeEingabe == null && ende(p) === p.bis);
    if (/zuerst auf „Läuft wieder“/.test(f) && l?.art !== 'Pausiert') merke('Rat Läuft wieder, kein Knopf', f);
    if (/zuerst auf „Vorzeitig beendet“/.test(f)) { const a = loestAb(JETZT - S.vor); if (!knopf(a)) merke('Rat zuerst Vorzeitig beendet, kein Knopf', f + JSON.stringify(a)); }
    if (/ist damit auch beendet/.test(f)) { const m = f.match(/ist damit auch beendet: (.*?), seit (.*?)\. Tipp/), p = pumpen().find(e => name(e) === m[1] && zeitVon(abs(e)) === m[2] && knopf(e)); if (!p) merke('Rat dort danach Vorzeitig beendet, kein Knopf', f + ' || ' + JSON.stringify(pumpen())); }
  }
  for (const e of W.eintraege) if (e.abbruch) { const b = abs(e) + e.std * 60; if (b > JETZT + .5) merke('Abbruch in der Zukunft', JSON.stringify(e)); if (e.std < 0) merke('Abbruch vor Beginn', JSON.stringify(e)); if (e.geplant && e.std > e.geplant[2] + .01) merke('Abbruch nach geplantem Ende', JSON.stringify(e)); if (e.geplant && e.du > e.geplant[0]) merke('mehr als geplant', JSON.stringify(e)); if (e.geplant && e.spaeter > e.geplant[1] + 1e-9) merke('später mehr als geplant', JSON.stringify(e)); if (e.geplant && Math.abs(e.spaeter - Math.max(0, e.du - (e.geplant[0] - e.geplant[1]))) > .006) merke('Abbruch: Sofortteil stimmt nicht mehr mit geplant', JSON.stringify(e)); }
  if (/In dieser App ist nichts mehr zu tun/.test(t) && !S.frage) { const e = eintrag(S.id); if (offenerAbbruch(e) || W.eintraege.some(y => offenerAbbruch(y) === e)) merke('nichts mehr zu tun falsch', JSON.stringify(e)); }
  if (S.blatt === 'eintrag' && !S.frage && eintrag(S.id)?.verz && /Tipp im Eintrag auf „Vorzeitig abgebrochen“/.test(t) && !/Löschen|Vorzeitig abgebrochen Eintrag/.test(t)) merke('Abbruchknopf fehlt', t);
};
