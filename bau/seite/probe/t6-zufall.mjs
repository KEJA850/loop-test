// Freier Zufall über die Brücke: Tipps, dazwischen vergeht Zeit, sie reist, das Speichern scheitert, Antworten gehen verloren, die Seite wird neu geladen
// node t6-zufall.mjs [Startzahl] [Schritte] [ruhig]. ruhig: ohne Störungen. Ausgang 1 bei einem Fund, mit dem Weg dorthin
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { oeffneApp, starteChrome, hier } from './app.mjs';
import { pruefeVerlauf } from './gruppe.mjs';

const [saat = 1, schritte = 400, art = ''] = process.argv.slice(2);
let s = +saat * 7919 % 2147483647 || 1;
const z = () => { s = s * 48271 % 2147483647; return s / 2147483647; }, wahl = l => l[Math.floor(z() * l.length)];
const GEWICHT = { taste: .25, vor: .5, abbrechen: .25, blattzurueck: .35, tab: .4, nein: .4, feld: .6, artzeigen: .2, essvor: .4, ja: 3, fragen: 3, zeitok: 3, notizok: 2, eintragen: 2, oeffne: 1.5, wertspeichern: 3, fingerok: 3, abbruchok: 3, favok: 3, aendern: 2, bildwahl: .1, bildweg: .1, iphone: .2, design: .2, modus: .2, aussen: .2, vorbereiten: .2, suchen: .3 };
// Das hätte die Seite schon selbst sperren oder richtig schicken müssen
const NIE = ['zukunft', 'reihenfolge', 'ueberschneidet', 'grenze', 'feld', 'unvollstaendig', 'nur_kern', 'unbekannt', 'falsche_phase', 'ankuendigung', 'passt_nicht', 'gibt_es_schon', 'nummer_vergeben', 'gibt_es_nicht'];
const SWIFT = (process.env.KERN || '').includes('--swift');
const chrome = await starteChrome(), funde = [], zahl = {};
const zaehl = n => { zahl[n] = (zahl[n] || 0) + 1; };
const LAGEN = ['normal', 'nachmittag', 'pause', 'reise', 'heimreise', 'sommerzeit', 'uhr_heimreise', 'nach_dem_sport', 'abgeloest', 'erster_tag', 'zwei_reisen', 'einrichtung', 'neuseeland'];
const wieNeu = readFileSync(join(hier, '../../../mitlauf-design/tests/beweise/wie-neu.js'), 'utf8');
let gemacht = 0;
while (gemacht < +schritte && !funde.length) {
  const lage = wahl(LAGEN), a = await oeffneApp({ chrome, lage }), spur = [`LAGE:${lage}`];
  await a.js(wieNeu);
  const fund = async was => { funde.push(was); console.log(`FUND ${was}\n     ${spur.slice(-14).join(' > ')}\n     ${(await a.text().catch(() => '')).slice(0, 260)}`); };
  let zucker = 122, gelesen = 0;
  for (let i = 0; i < 70 && gemacht < +schritte && !funde.length; i++, gemacht++) {
    const r = z(), stoer = art !== 'ruhig';
    if (r < .05) { const m = wahl([1, 1, 2, 7, 45, 200, 700]); spur.push(`UHR+${m}`); zaehl('uhr'); await a.minuten(m); }
    else if (r < .08) { zucker = 60 + Math.floor(z() * 200); spur.push('ZUCKER'); await a.befehl({ tu: 'zucker', zucker: { zustand: wahl(['wert', 'wert', 'tief', 'hoch', 'alt', 'waermt']), wert: zucker, pfeil: '→', wort: 'stabil', letzter: { art: 'wert', wert: 120, zeit: '2027-01-30T10:00:00.000+01:00' } } }); }
    else if (r < .10 && lage !== 'neuseeland') { const zone = wahl(['Europe/Zurich', 'Europe/London', 'America/New_York']); spur.push(`REISE:${zone}`); zaehl('reise'); await a.stelleUhr(a.jetzt + wahl([1, 90, 500]) * 60000); await a.kernNur({ tu: 'zone', zone }); await a.befehl({ tu: 'rueckkehr' }); }
    else if (r < .16) {
      // Neu laden: Ist etwas offen, muss derselbe Bildschirm wiederkommen
      // Ausgenommen: eine schon beendete Umstellung nur ansehen. Der Kern hält das für ein gespeichertes „Läuft wieder“ und zeigt „Heute“ (Vertrag 6.3 Nr. 5). Entschieden am 26.12.2026 (Nr. 29): Der Kern aus Swift macht es schon richtig, das Modell noch nicht
      // Ausgenommen auch: beim ersten Start ließ sich nur der Schritt oder das Insulin nicht speichern. Das steht im Protokoll, nach dem Laden gilt wieder das Gespeicherte (nach.js, AKTION_ZU)
      const offen = await a.js(`!!umschlag(S)&&!SENDET&&!(S.nochmal&&/^\\{"(schritt|insulin)":[^,]*\\}$/.test(JSON.stringify(umschlag(S)?.frage?.tun?.inhalt??null)))${SWIFT ? '' : '&&!(S.blatt==="eintrag"&&eintrag(S.id)?.endeEingabe!=null)'}`), vorher = await a.js('(()=>{const s=S.meldung;S.meldung="";const t=telefon(S);S.meldung=s;return ohneMerker(t).replace(/data-w="\\d+"/g,"")})()');
      spur.push('NEU'); zaehl('neu geladen');
      await a.lade(); await a.js(wieNeu);
      const nachher = await a.js('(()=>{S.meldung="";return ohneMerker(telefon(S)).replace(/data-w="\\d+"/g,"")})()');
      if (offen && vorher.replace(/vergleich (offen)?"/g, 'vergleich"') !== nachher.replace(/vergleich (offen)?"/g, 'vergleich"')) { let k = 0; while (vorher[k] === nachher[k]) k++; if (process.env.LAUT) console.log(JSON.stringify(a.hin.findLast(x => x.auftrag === 'sichern').inhalt), JSON.stringify(a.her.at(-1).uhr), await a.js('JSON.stringify([S.fest,S.vor,S.vorAlt,JETZT,[...FEST]])')); await fund(`nach dem Neuladen anders: …${vorher.slice(k - 60, k + 90)}… statt …${nachher.slice(k - 60, k + 90)}…`); }
    } else {
      const wie = stoer && z() < .12 ? wahl(['scheitert', 'antwort weg', 'auftrag weg']) : '';
      if (wie === 'scheitert') await a.kernNur({ tu: 'scheitert', datei: wahl(['protokoll.json', 'protokoll.json', 'eigenes.json']), mal: 1 });
      if (wie === 'antwort weg') a.stoerung = { her: t => !JSON.parse(t).antwort };
      if (wie === 'auftrag weg') a.stoerung = { hin: x => ['sichern', 'gezeichnet', 'fehler_melden'].includes(x.auftrag) };
      const zufall = [z(), z(), z()];
      const was = await a.js(`(()=>{sperrBis=0;const Z=${JSON.stringify(zufall)},G=${JSON.stringify(GEWICHT)},vorn=T.querySelector(".frage")||T.querySelector(".blatt")||T.querySelector(".teilen")||T;
        const feld=vorn.querySelector("[data-eingabe]");if(feld&&!T.querySelector(".frage")&&Z[0]<.2){feld.value=["Müsli & Obst","Die Kurve war weg.","","a <b>","  Rand  ","4 IE zu spät"][Math.floor(Z[1]*6)];feld.dispatchEvent(new Event("input",{bubbles:true}));return "TEXT:"+feld.value}
        const l=[...vorn.querySelectorAll("[data-tu]")].filter(b=>!b.disabled&&!b.closest("[inert]"));if(!l.length)return "";
        const g=l.map(b=>G[b.dataset.tu]??1);let r=Z[2]*g.reduce((x,y)=>x+y);const b=l[Math.max(0,g.findIndex(x=>(r-=x)<0))];const t=b.dataset.tu+(b.dataset.w?":"+b.dataset.w:"");const f=S.frage;probe.frage=b.dataset.tu==="ja"&&f?{tu:f.tu,text:S.nochmal&&S.gefragt?S.gefragt.text:f.text}:null;b.click();return t})()`);
      spur.push(was + (wie ? ` (${wie})` : '')); zaehl('tipp'); if (wie) zaehl(wie);
      await a.ruhe();
      if (wie.endsWith('weg')) {
        a.stoerung = null;
        // Wartet sie jetzt vergeblich, hilft die Rückkehr oder der neue Anfang nach 15 Sekunden
        if (await a.js('!!WARTE')) { if (z() < .5) { spur.push('RÜCKKEHR'); await a.befehl({ tu: 'rueckkehr' }); } else { spur.push('15 SEKUNDEN'); await a.js('WARTE.sichtbar=15000;wecke(WARTE)'); await a.ruhe(); } }
      }
      await a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 0 }); await a.kernNur({ tu: 'scheitert', datei: 'eigenes.json', mal: 0 });
      // Die Uhrzeit in der Rückfrage ist die, die hinübergeht
      const x = a.hin.slice(gelesen).find(y => y.auftrag === 'eintrag_anlegen' && y.inhalt.dosis), f = await a.js('probe.frage');
      if (x && f?.tu === 'dosis' && !f.text.includes(x.inhalt.zeit.slice(11, 16))) await fund(`gefragt ${f.text.slice(0, 120)}, gebucht ${x.inhalt.zeit}`);
      gelesen = a.hin.length;
      const st = a.her.at(-1); const e = st.protokoll?.eintraege.find(y => y.vergleich === 'rechnet');
      if (e && z() < .8) await a.befehl(z() < .8 ? { tu: 'loop', ie: Math.round(z() * 80) / 10, null_grund: 'tief' } : { tu: 'loop', ergebnis: { art: 'keine', grund: 'unklar', fehler: 'gespielt' } });
      if (await a.js('S.blatt==="laden"')) await a.befehl({ tu: 'schicke', anlass: 'ereignis', ereignis: { art: 'teilen', ergebnis: wahl(['menue_offen', 'kaputt', 'abgebrochen']), mit: null } });
    }
    if (process.env.LAUT) console.log(gemacht, spur.at(-1));
    const nein = a.her.find(n => n.antwort && !n.antwort.ok && NIE.includes(n.antwort.grund));
    if (nein) await fund(`Der Kern lehnt ab: ${JSON.stringify(nein.antwort)} ${JSON.stringify(a.hin.findLast(x => x.nummer === nein.antwort.nummer)?.inhalt).slice(0, 500)}`);
    const mist = a.hin.find(x => x.auftrag === 'fehler_melden'); if (mist) await fund(`gemeldet: ${JSON.stringify(mist.inhalt)}`);
    const verlauf = pruefeVerlauf(a); if (verlauf) await fund(verlauf);
    if (a.konsole.length) await fund(`Konsole: ${a.konsole[0].slice(0, 300)}`);
    if (await a.js('!!WARTE&&!SENDET||!WARTE&&!!SENDET&&BEREIT')) await fund('gesperrt, ohne zu warten');
    if (await a.js('!!WARTE')) { await a.ruhe(); if (await a.js('!!WARTE')) await fund('wartet noch, obwohl alles beantwortet ist'); }
    const t = await a.text(); if (/undefined|NaN|\bnull\b|\[object|Invalid/.test(t)) await fund('Unsinn im Text: ' + t.match(/.{30}(undefined|NaN|\bnull\b|\[object|Invalid).{20}/)?.[0]);
    if (i % 5 === 4 && !await a.js('faellig||!BEREIT')) { const anders = await a.js('wieNeu()'); if (anders) await fund('Bild ist nicht wie neu gemalt: ' + anders.slice(0, 300)); }
  }
  // Am Ende: Was auf der Platte steht, hat sie jeweils genau einmal bestätigt
  const p = (await a.platte()).protokoll, ids = [p.eintraege, p.pumpe, p.fingertests, p.notizen, p.umstaende].flat().map(x => x.id);
  if (new Set(ids).size !== ids.length) await fund('etwas steht doppelt auf der Platte');
  zaehl('Seiten'); zahl.gebucht = (zahl.gebucht || 0) + p.gebucht.length;
  await a.zu();
}
await chrome.zu();
console.log(`Startzahl ${saat}: ${gemacht} Schritte, ${funde.length} Funde, ${JSON.stringify(zahl)}`);
process.exit(funde.length ? 1 : 0);
