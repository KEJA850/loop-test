// Nach jeder Kette aus gescheitertem Speichern und „Nochmal speichern“ steht im Protokoll genau das, was sie zuerst bestätigt hat, Feld für Feld (Fund „mit dem Pen“ wurde zu „mit der Pumpe“)
// Das Soll steht hier von Hand, aus dem Getippten. Es kommt nie aus dem, was die Seite schickt
// node t7-nochmal-speichern.mjs [Fall] [--saat=1] [--ketten=3]
import { gruppe, GEBUCHT } from './gruppe.mjs';

const schalter = n => process.argv.find(a => a.startsWith(`--${n}=`))?.split('=')[1];
let saat = +(schalter('saat') ?? 1) * 7919 % 2147483647;
const z = () => { saat = saat * 48271 % 2147483647; return saat / 2147483647; }, wahl = l => l[Math.floor(z() * l.length)];
const ID = n => `${n.toString(16).toUpperCase().padStart(8, '0')}-7A52-4C0B-9A57-0D1E5B7C2A11`;
const JETZT = '2027-02-03T12:41:33.412+01:00';
const oeffne = (n, tab = 'verlauf') => async a => { await a.k('tab', tab); await a.k(tab === 'daten' ? 'notizoeffne' : 'oeffne', await a.js(`ZAHL_ZU.get("${ID(n)}")`)); };
const neu = liste => p => p[liste].filter(x => !x.id.startsWith('0000'));
const alt = (liste, n) => p => p[liste].filter(x => x.id === ID(n));

// Name, Weg bis vor die letzte Bestätigung, die Bestätigung, was die Rückfrage nennt, wo es danach steht, das Soll
const FAELLE = [
  ['Mahlzeit mit der Pumpe', async a => { await a.k('eintragen'); await a.tipp('45'); await a.k('feld', 'dosis'); await a.tipp('4,5'); await a.k('fragen'); }, ['ja'], ['4,5 IE', '45 g', '12:41'], neu('eintraege'), { art: 'mahlzeit', gramm: 45, dosis: 4.5, womit: 'pumpe', zeit: JETZT, tempo: 'normal', essen_zeit: JETZT, verzoegert: null, gegen_unterzucker: false }],
  ['Mahlzeit mit dem Pen, langsam, 10 Minuten später', async a => { await a.k('eintragen'); await a.tipp('62'); await a.k('feld', 'dosis'); await a.tipp('6'); await a.k('essen'); await a.k('tempo', 'langsam'); await a.k('essvor', '5'); await a.k('essvor', '5'); await a.k('essenok'); await a.k('fragen'); }, ['ja', 'pen'], ['6,0 IE', '62 g', '12:41', 'langsam'], neu('eintraege'), { art: 'mahlzeit', gramm: 62, dosis: 6, womit: 'pen', zeit: JETZT, tempo: 'langsam', essen_zeit: '2027-02-03T12:51:33.412+01:00', verzoegert: null }],
  ['Korrektur mit dem Pen, 1 Stunde zurück', async a => { await a.k('eintragen'); await a.k('art', 'Korrektur'); await a.tipp('1,5'); await a.k('zeit', 'eintrag'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('fragen'); }, ['ja', 'pen'], ['1,5 IE', '11:41'], neu('eintraege'), { art: 'korrektur', gramm: null, dosis: 1.5, womit: 'pen', zeit: '2027-02-03T11:41:00.000+01:00', tempo: null, essen_zeit: null }],
  ['Verzögerter Bolus', async a => { await a.k('eintragen'); await a.tipp('80'); await a.k('feld', 'dosis'); await a.tipp('7'); await a.k('verz'); await a.tipp('3'); await a.k('feld', 'std'); await a.tipp('2'); await a.k('fragen'); }, ['ja'], ['7,0 IE', '80 g', '3,0 IE verteilt über 2 h'], neu('eintraege'), { art: 'mahlzeit', gramm: 80, dosis: 7, womit: 'pumpe', zeit: JETZT, verzoegert: { spaeter: 3, dauer_h: 2, abgebrochen: null, geplant: null } }],
  ['Nur Essen, davor eine Dosis getippt', async a => { await a.k('eintragen'); await a.tipp('33'); await a.k('feld', 'dosis'); await a.tipp('2'); await a.k('art', 'Nur Essen'); await a.k('fragen'); }, ['ja'], ['2,0 IE'], neu('eintraege'), { art: 'nur_essen', gramm: 33, dosis: null, womit: null, zeit: JETZT }],
  ['Nur Essen gegen Unterzucker, ohne Rückfrage', async a => { await a.k('eintragen'); await a.k('art', 'Nur Essen'); await a.tipp('15'); await a.k('hypo'); }, ['fragen'], null, neu('eintraege'), { art: 'nur_essen', gramm: 15, dosis: null, tempo: 'schnell', gegen_unterzucker: true, zeit: JETZT }],
  ['Eintrag ändern: Dosis und Uhrzeit', async a => { await oeffne(0x100)(a); await a.k('aendern'); await a.k('feld', 'dosis'); await a.tipp('5'); await a.k('zeit', 'eintrag'); await a.k('vor', '+5'); await a.k('zeitok'); await a.k('fragen'); }, ['ja'], ['5,0 IE', '45 g', '10:37'], alt('eintraege', 0x100), { art: 'mahlzeit', gramm: 45, dosis: 5, womit: 'pumpe', zeit: '2027-02-03T10:37:00.000+01:00', frueher: 1 }],
  ['Eintrag ändern: auf Korrektur', async a => { await oeffne(0x102)(a); await a.k('aendern'); await a.k('art', 'Korrektur'); await a.k('fragen'); }, ['ja'], ['3,5 IE', '38 g Essen werden aus dem Eintrag entfernt'], alt('eintraege', 0x102), { art: 'korrektur', gramm: null, dosis: 3.5, womit: 'pumpe', zeit: '2027-02-03T07:20:31.900+01:00', essen_zeit: null, frueher: 1 }],
  ['Bolus abgebrochen', async a => { await oeffne(0x106)(a); await a.k('abbruch'); await a.tipp('4'); await a.k('zeit', 'abbruch'); await a.k('vor', '+5'); await a.k('zeitok'); }, ['abbruchok'], null, alt('eintraege', 0x106), { art: 'korrektur', dosis: 4, womit: 'pumpe', zeit: '2027-02-03T12:01:44.600+01:00', frueher: 1 }],
  ['Eintrag löschen', async a => { await oeffne(0x103)(a); await a.k('loeschen'); }, ['ja'], ['1,0 IE'], alt('eintraege', 0x103), { geloescht: true, dosis: 1, frueher: 0 }],
  ['Bewerten', oeffne(0x100), ['note', 'zu wenig'], null, alt('eintraege', 0x100), { note: 'zu wenig', bewertungen: 1, frueher: 0 }],
  ['Pumpe pausiert, 30 Minuten zurück', async a => { await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Pausiert'); await a.k('zeit', 'eintrag'); await a.k('vor', '30'); await a.k('zeitok'); await a.k('fragen'); }, ['ja'], ['pausiert', '12:11'], neu('pumpe'), { art: 'pausiert', beginn: '2027-02-03T12:11:00.000+01:00', ende: null, rate: null, prozent: null }],
  ['Pumpe weniger, 30 Prozent, 2 Stunden', async a => { await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Weniger'); await a.tipp('30'); await a.k('feld', 'dauer'); await a.tipp('2'); await a.k('fragen'); }, ['ja'], ['30 %', '12:41', '14:41'], neu('pumpe'), { art: 'weniger', beginn: JETZT, geplant: '2027-02-03T14:41:33.412+01:00', ende: '2027-02-03T14:41:33.412+01:00', rate: null, prozent: 30 }],
  ['Pumpe mehr, 1,25 IE je Stunde', async a => { await a.k('eintragen'); await a.k('art', 'Pumpe'); await a.k('pumpe', 'Mehr'); await a.k('prozent'); await a.tipp('1,25'); await a.k('feld', 'dauer'); await a.tipp('1'); await a.k('fragen'); }, ['ja'], ['1,25 IE/h', '13:41'], neu('pumpe'), { art: 'mehr', beginn: JETZT, geplant: '2027-02-03T13:41:33.412+01:00', rate: 1.25, prozent: null }],
  ['Fingertest', async a => { await a.k('fingertest'); await a.tipp('115'); await a.k('zeit', 'eintrag'); await a.k('vor', '+5'); await a.k('zeitok'); }, ['fingerok'], null, neu('fingertests'), { wert: 115, zeit: '2027-02-03T12:36:00.000+01:00' }, { umgebung: { zucker: { zustand: 'alt', letzter: { art: 'wert', wert: 122, zeit: '2027-02-03T12:10:33.412+01:00' } } } }],
  ['Wert', async a => { await a.k('tab', 'einstellungen'); await a.k('werteblatt'); await a.k('wert', 'Basalrate'); await a.tipp('0,85'); await a.k('zeit', 'wert'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('wertspeichern'); }, ['ja'], ['0,85', '11:41'], p => p.werte.filter(w => w.name === 'Basalrate').slice(-1), { ab: '2027-02-03T11:41:00.000+01:00', zeilen: [['00:00', 0.85], ['06:00', 0.95]], nur: false }],
  ['Insulin', async a => { await a.k('tab', 'einstellungen'); await a.k('insulinblatt'); await a.k('insulin', 'Fiasp'); await a.k('vor', '+60'); await a.k('zeitok'); }, ['ja'], ['Fiasp', '11:41'], p => p.insulin.slice(1), { name: 'Fiasp', ab: '2027-02-03T11:41:00.000+01:00' }],
  ['Uhr der Pumpe', async a => { await a.k('tab', 'einstellungen'); await a.k('pumpenuhrblatt'); await a.k('pumpenuhr', 'nein'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('vor', '0'); await a.k('vor', '+5'); }, ['zeitok'], null, p => p.pumpenuhr.slice(1), { abstand: 0, ab: '2027-02-03T12:36:00.000+01:00' }],
  ['Notiz mit Art', async a => { await a.k('notiz'); await a.k('notizart', 'sport'); await a.schreib('notiztext', 'Laufen & Rad'); await a.k('zeit', 'eintrag'); await a.k('vor', '+60'); await a.k('zeitok'); await a.k('zeit', 'notizende'); await a.k('vor', '+5'); await a.k('zeitok'); }, ['notizok'], null, neu('notizen'), { text: 'Laufen & Rad', zeit: '2027-02-03T11:41:00.000+01:00', seite: 'Heute', umstand: { art: 'sport', beginn: '2027-02-03T11:41:00.000+01:00', ende: '2027-02-03T12:36:00.000+01:00' } }],
  ['Notiz ändern', async a => { await oeffne(0x402, 'daten')(a); await a.schreib('notiztext', 'Kurve wieder da'); }, ['notizok'], null, alt('notizen', 0x402), { text: 'Kurve wieder da', zeit: '2027-02-03T07:25:02.100+01:00', umstand: null }],
  ['Notiz löschen', async a => { await oeffne(0x402, 'daten')(a); await a.k('notizweg'); }, ['ja'], ['Kevin bekommt sie dann nicht'], alt('notizen', 0x402), { geloescht: true, text: '' }],
  ['Besonderer Tag', async a => { await a.k('tab', 'verlauf'); }, ['besonders', '2027-02-02'], null, p => p.tage.filter(t => t.datum === '2027-02-02'), { datum: '2027-02-02', besonders: true }]
];

await gruppe('Nochmal speichern', async ({ p, app, fall }) => {
  for (const [name, weg, bestaetige, nennt, wo, soll, mehr] of FAELLE) for (let kette = 0; kette < +(schalter('ketten') ?? 3); kette++) {
    await fall(name, async () => {
      const a = await app({ ...mehr }), spur = [];
      await weg(a);
      const frage = await a.frage();
      if (nennt) p(`${name}: Rückfrage`, nennt.join(', '), frage, nennt.every(n => frage.includes(n)));
      const davor = (await a.platte()).protokoll;
      const scheitere = () => a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 1 });
      const heil = () => a.kernNur({ tu: 'scheitert', datei: 'protokoll.json', mal: 0 });
      // Das erste Mal scheitert immer, danach entscheidet der Zufall
      await scheitere(); await a.k(...bestaetige);
      const male = 1 + Math.floor(z() * 4);
      for (let i = 0; i < male; i++) {
        const f = await a.frage();
        if (!/^Nicht gespeichert/.test(f)) { p(`${name}: ${spur.join(' > ')}`, 'Nicht gespeichert', f || (await a.text()).slice(0, 200), false); return; }
        for (const s of [wahl(['', '', 'neu geladen', '1 Minute', 'Rückkehr', '20 Minuten']), wahl(['', 'neu geladen', 'Zucker'])]) {
          if (!s) continue;
          spur.push(s);
          if (s === 'neu geladen') await a.lade();
          if (s === '1 Minute') await a.minuten(1);
          if (s === '20 Minuten') await a.minuten(20);
          if (s === 'Rückkehr') await a.befehl({ tu: 'rueckkehr' });
          if (s === 'Zucker') await a.befehl({ tu: 'zucker', zucker: { zustand: 'wert', wert: 160, pfeil: '→', wort: 'stabil' } });
        }
        const jetzt = await a.frage();
        if (!/^Nicht gespeichert/.test(jetzt)) { p(`${name}: ${spur.join(' > ')}`, '„Nicht gespeichert“ steht noch da', jetzt || (await a.text()).slice(0, 200), false); return; }
        const letztes = i === male - 1, art = letztes ? wahl(['gut', 'gut', 'Antwort weg', 'Auftrag weg']) : wahl(['scheitert', 'scheitert', 'Auftrag weg, scheitert']);
        spur.push(`nochmal (${art})`);
        if (/scheitert/.test(art)) await scheitere(); else await heil();
        const aufhalten = /Auftrag weg/.test(art), stumm = art === 'Antwort weg';
        if (aufhalten) a.stoerung = { hin: x => ['sichern', 'gezeichnet'].includes(x.auftrag) };
        if (stumm) a.stoerung = { her: t => !JSON.parse(t).antwort };
        await a.k('ja');
        a.stoerung = null;
        if (await a.js('!!WARTE')) await a.befehl({ tu: 'rueckkehr' });
        // Hat sich inzwischen geändert, was in der Rückfrage steht, zeigt sie zuerst die neue. Dieselbe Antwort noch einmal
        if (/Das hat sich gerade geändert/.test(await a.frage())) { spur.push('neue Rückfrage'); if (/scheitert/.test(art)) await scheitere(); await a.k(...bestaetige); if (await a.js('!!WARTE')) await a.befehl({ tu: 'rueckkehr' }); }
      }
      const prot = (await a.platte()).protokoll, l = wo(prot), e = l[0], ist = {};
      for (const k of Object.keys(soll)) ist[k] = !e ? undefined : k === 'frueher' || k === 'bewertungen' ? e[k].length - (davor.eintraege.find(x => x.id === e.id)?.[k].length ?? 0) : k === 'note' ? e.bewertungen.at(-1)?.note : k === 'geloescht' ? !!e.geloescht : k === 'umstand' ? (u => u ? { art: u.art, beginn: u.beginn, ende: u.ende } : null)(prot.umstaende.find(u => u.id === e.umstand && !u.geloescht)) : e[k];
      const b = GEBUCHT(a.hin);
      p(`${name}: ${spur.join(' > ')}`, `einmal: ${JSON.stringify(soll)}`, `${l.length} Mal: ${JSON.stringify(ist)}`, l.length === 1 && JSON.stringify(ist) === JSON.stringify(soll));
      p(`${name}: die Nachrichten`, 'immer dieselbe Nummer, derselbe Inhalt', [...new Set(b.map(x => x.nummer + JSON.stringify(x.inhalt)))], new Set(b.map(x => x.nummer + JSON.stringify(x.inhalt))).size === 1);
      p(`${name}: sonst ist nichts dazugekommen`, 'eine Buchung', prot.gebucht.length - davor.gebucht.length, prot.gebucht.length - davor.gebucht.length === 1 && !await a.frage().then(f => /^Nicht/.test(f)));
    });
  }
});
