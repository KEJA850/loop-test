// Baut absichtlich Fehler in vor.js, nach.js und die Teile von regeln.js ein, die nur die Brücke braucht. Jeder muss in einer Prüfung auffallen
// node mutanten.mjs [Teil des Namens] [--zeit=170] [--merk=<Datei>]
import { mkdtempSync, writeFileSync, readFileSync, rmSync, existsSync } from 'node:fs';
import { spawn } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { baueApp } from '../bauen.mjs';

const hier = dirname(fileURLToPath(import.meta.url)), args = process.argv.slice(2), nur = args.find(a => !a.startsWith('--')), schalter = n => args.find(a => a.startsWith(`--${n}`))?.split('=')[1];
const S = 't1-stoerungen', A = 't2-auftraege', Z = 't3-zahl-zuerst-die-dosis', R = 't4-zeichnen-und-reisen', G = 't5-sicherung-und-tempo', K = 't7-nochmal-speichern';
const V = 'vor.js', N = 'nach.js';
// [Name, Datei, alt, neu, Prüfung, Fall, dazu eine zweite Stelle: Datei, alt, neu]
export const M = [
  // Loops Zahl
  ['Zahl neben „rechnet“ wird gezeigt', V, 'roh.vergleich === "rechnet" ? { ...roh, ...nochNichts } : roh', 'roh', Z, 'kaputter'],
  ['„Wirkt noch“ während Loop rechnet', V, 'if (!w || W.eintraege.some(rechnet)) return null;', 'if (!w) return { insulin: 0, essen: 0, insulin_kurve: [], essen_kurve: [] };', Z, 'Mahlzeit'],
  // Stand prüfen
  ['Doppelter Stand wird genommen', N, 'if (n.laufend <= LAUFEND) return;', 'if (n.laufend < LAUFEND) return;', S, 'Alte Stände'],
  ['Fremde Antwort auf laden gilt', N, "n.antwort?.nummer === LADEN?.nummer)", 'n.antwort)', S, 'Antwort auf das laden'],
  ['Bei der Rückkehr kein zweites laden', N, 'if (n.anlass === "rueckkehr") zumKern(LADEN.text);', '', S, 'Gesperrt'],
  ['Falscher Tag wird gezeichnet', V, 'if (n.uhr.heute !== n.uhr.jetzt.slice(0, 10)) return "heute";', '', S, 'Stand passt nicht'],
  ['Falscher Abstand wird gezeichnet', V, ' !== versatzAus(n.uhr.jetzt)) return "Zeitzone";', ' === 999) return "Zeitzone";', S, 'Stand passt nicht'],
  ['Doppelte Zeitzone wird gezeichnet', V, 'if (new Set(n.uhr.zonen.map(z => z.zone)).size !== n.uhr.zonen.length) return "Zeitzone doppelt";', '', S, 'Stand passt nicht'],
  ['Doppelte Kennung wird gezeichnet', V, 'kennungen.length ? null : "Kennung doppelt"', 'kennungen.length ? null : null', S, 'Stand passt nicht'],
  ['Zweimal schlecht: Die Hülle erfährt es nicht', N, 'if (SCHLECHT > 1) schreibe("gezeichnet", { laufend: Math.max(1, LAUFEND), ok: false, zeichen: 0 });', 'if (SCHLECHT > 1) return;', S, 'Schon der erste'],
  ['Wieder lesbar: Eingabe fehlt', N, 'if (!erste && STAND.zustand === "unlesbar" && n.zustand !== "unlesbar") {', 'if (false) {', S, 'Kein Stand lesbar'],
  ['Widersprüche werden nicht gemeldet', N, 'if (w && w !== GEMELDET) meldeFehler("Stand", w);', '', R, 'Kleine'],
  ['Hinweis nur vom Kern', V, 'STAND.hinweis && STAND.lagen.includes(STAND.hinweis) ? STAND.hinweis : obersteLage(STAND.lagen)', 'STAND.hinweis', R, 'Kleine'],
  ['„Wirkt noch“ bleibt stehen', V, 'return alter > 2 || alter < -1 ? null :', 'return alter < -1 ? null :', R, 'laufen von selbst'],
  ['„Wirkt noch“ aus der Zukunft', V, 'return alter > 2 || alter < -1 ? null :', 'return alter > 2 ? null :', R, 'Kleine'],
  ['HOCH heißt nur „Letzter Wert“', V, 'q.letzter.art === "wert" ? q.letzter.wert : q.letzter.art.toUpperCase()', 'q.letzter.wert', R, 'Jeder Zustand'],
  // Warten
  ['„Ja“ sperrt nicht sofort', N, '  SENDET = { lange: false, ziffern: a.name === "stand_holen" };      // Während sie nur einen neuen Stand holt, zählen Ziffern weiter\n  GESCHEITERT = null;', '  GESCHEITERT = null;', S, 'Antwort kommt spät'],
  // Zwei Riegel, jeder allein genügt: der Klick in regeln.js und fuehreAus. Darum beide zugleich
  ['Zweiter Tipp schickt noch einmal', N, 'if (!BEREIT || WARTE && !(ziffer && WARTE.name === "stand_holen")) return;', 'if (!BEREIT) return;', S, 'Antwort kommt spät', 'regeln.js', 'b.disabled || SENDET && !(SENDET.ziffern && BEIM_TIPPEN.includes(b.dataset.tu)) || performance', 'b.disabled || performance'],
  ['Kein „Das dauert einen Moment“', N, 'SENDET.lange = true;', '', S, 'Antwort kommt spät'],
  ['Nach 15 Sekunden passiert nichts', N, 'if (schon >= 15000) return vonVorn();', 'if (schon >= 15000) return;', S, 'Antwort kommt nie'],
  ['Zeit im Hintergrund zählt', N, 'WARTE.seit = null;', '', S, 'Im Hintergrund'],
  ['Rückkehr: Der Auftrag geht nicht noch einmal', N, 'if (SPEICHERT.includes(WARTE.name)) zumKern(WARTE.text); else warteNichtMehr();', 'if (!SPEICHERT.includes(WARTE.name)) warteNichtMehr();', S, 'Rückkehr während'],
  ['Rückkehr: Einstellungen gehen wieder auf', N, 'if (SPEICHERT.includes(WARTE.name)) zumKern(WARTE.text); else warteNichtMehr();', 'zumKern(WARTE.text);', S, 'Rückkehr beim'],
  ['Neues Bild nimmt sofort Tipps an', N, '    sperrBis = performance.now() + 400;\n    zeichne();', '    sperrBis = 0;\n    zeichne();', R, 'Ein Klick, während'],
  ['Zeitgeber ersetzt das Warten', N, 'const warum = !WARTE && document', 'const warum = document', S, 'Der eigene Zeitgeber'],
  ['Beim Holen getippt, nicht gesichert', N, 'WARTE && WARTE.name !== "stand_holen" ||', 'WARTE ||', 't8-jede-ziffer', 'Antwort kommt'],
  ['Alter Stand: Nur Ziffern zählen sofort', 'regeln.js', '["taste", "feld", "art", "pumpe", "prozent", "verz", "zeileneu", "zeileweg"]', '["taste"]', 't8-jede-ziffer', 'alt'],
  ['Die Einheit wechselt nicht mit', 'regeln.js', '"pumpe", "prozent", "verz"', '"pumpe", "verz"', 't8-jede-ziffer', 'Einheit'],
  ['Alter Stand: Ziffern zählen nicht', N, 'const warum = !ziffer && warumHolen();', 'const warum = warumHolen();', 't8-jede-ziffer', 'alt'],
  ['Ziffern gehen verloren, während sie den Stand holt', N, 'WARTE && !(ziffer && WARTE.name === "stand_holen")', 'WARTE', 't8-jede-ziffer', 'geholt'],
  ['Ziffern gehen verloren: Der Klick ist gesperrt', 'regeln.js', 'SENDET && !(SENDET.ziffern && BEIM_TIPPEN.includes(b.dataset.tu))', 'SENDET', 't8-jede-ziffer', 'geholt'],
  ['Über die Brücke wird jede Ziffer ausgetauscht', 'regeln.js', 'if (steht && text && imSelbenBlatt) {', 'if (false) {', 't8-jede-ziffer', 'nichts'],
  ['Alter Stand: Sie holt keinen', N, 'Math.abs(Date.now() - ZULETZT) > 3 * 60000 ? "alt" : null', 'null', S, 'Lange kein Stand'],
  ['Nach Mitternacht zählt der Tipp', N, '  if (warum) return holeStand(warum);\n  versorge', '  versorge', S, 'Lange kein Stand'],
  // Antworten
  ['Pen wird zur Pumpe', N, 'frageGescheitert(f, w.w ?? S.pen);', 'frageGescheitert(f, w.w);', S, 'Speichern scheitert'],
  ['„Nochmal“ mit neuer Nummer', N, 'WARTE.nummer = S.teile[WARTE.teil].nummer;', 'WARTE.nummer = neueKennung();', S, 'Speichern scheitert'],
  ['„Nochmal“ schaltet die Bewertung um', N, 'if (nochmal) return { name: S.frage.auftrag.auftrag, inhalt: S.frage.auftrag.inhalt, danach: p.S };', 'if (nochmal) return { name: "bewerten", inhalt: { id: S.frage.auftrag.inhalt.id, note: null }, danach: p.S };', S, 'Bewertung'],
  ['Wächter: „Nochmal speichern“', N, 'case "speichern": return a.was ? weiseAb(w) : liessSichNichtSpeichern(w);', 'case "speichern": return liessSichNichtSpeichern(w);', S, 'Wächter'],
  ['S4 ohne „Nicht nochmal Insulin abgeben“', N, 'abgelehnt(neueDosis(a));', 'abgelehnt(false);', S, 'Wächter'],
  ['Veraltet: gleich abgewiesen', N, 'if (w.versuch < 2) {', 'if (false) {', S, 'Veralteter Stand'],
  ['Veraltet: hört nie auf', N, 'versuch: w.versuch + 1 });', 'versuch: w.versuch + (w.versuch < 1 ? 1 : 0.2) });', S, 'Dreimal'],
  ['Veraltet: bucht trotz anderer Rückfrage', N, '    frageNeu(S);\n    if (S.frage !== frage) return;\n  }', '  }', S, 'Veraltet, und'],
  ['zu_alt mit falschem Satz', N, '    case "zu_alt": return zuAlt();\n', '', S, 'Nummer schon'],
  ['Pause zu alt: keine Uhrzeitwahl', N, 'if (S.art === "Pumpe" && S.pumpe === "Pausiert" && S.blatt === "eintragen") {', 'if (false) {', S, 'Pause zu alt'],
  ['Nummer vergeben: S4', N, '    case "nummer_vergeben": return schonDa(a.was && ZAHL_ZU.get(a.was));\n', '', S, 'Nummer schon'],
  ['Kein sichern nach kevin_bestaetigt', N, 'if (w.name === "kevin_bestaetigt" || ', 'if (', A, 'Senden'],
  // Aufträge
  ['Zeit ohne Sekunden', N, 'alsZeitpunkt(genau(t, s), abstandUm(t, s))', 'alsZeitpunkt(t, abstandUm(t, s))', A, 'Verzögerter'],
  ['Zeit mit dem Abstand von jetzt', N, 'alsZeitpunkt(genau(t, s), abstandUm(t, s))', 'alsZeitpunkt(genau(t, s), hier(t))', R, 'Vor der Landung'],
  ['Unverändertes geht mit hinüber', N, 'if (neu.g !== alt.g) x.gramm = neu.g;', 'x.gramm = neu.g;', A, 'Eintrag ändern'],
  ['Essenszeit fehlt beim Wechsel', N, 'else if (zumEssen || neu.zeit !== alt.zeit) x.zeit', 'else if (false) x.zeit', A, 'Eintrag ändern'],
  ['Sekunden der Dosis weg beim Wechsel', N, 'if (zumEssen && neu.zeit === alt.zeit + alt.essvor) x.zeit', 'if (false) x.zeit', A, 'Sekunden bleiben'],
  ['Ankündigung fehlt', N, 'vergleich_weg: passtNichtMehr(S, eintrag(S.aendern))', 'vergleich_weg: false', A, 'Eintrag ändern'],
  ['Alte Stände falsch gezählt', V, 'alteStaende: e.alte_staende', 'alteStaende: 0', A, 'Eintrag ändern'],
  ['Pod gehört zur Mahlzeit', N, "name: \"pumpe_anlegen\", teil: \"pumpe\",", 'name: "pumpe_anlegen",', A, 'Umstellung'],
  ['Pumpen-Teil behält seine Kennung', N, '[WARTE.teil]: neuerTeil(!!S.teile[WARTE.teil]?.id)', '', A, 'Umstellung'],
  ['Prozent als IE je Stunde', N, 'rate: e.rate ?? null, prozent: e.prozent ?? null }', 'rate: e.rate ?? e.prozent ?? null, prozent: null }', A, 'Umstellung'],
  ['Was wieder gilt, ohne Sekunden', N, 'staende.findLast(w => ganzeMinute(w.ab) === x.ab)?.ab ?? zeitpunktAus(x.ab)', 'zeitpunktAus(x.ab)', A, 'Wert berichtigen'],
  ['Pumpenuhr: Abstand zum iPhone statt zur Weltzeit', N, 'abstand: hier(JETZT) - (S.ziel === "andereseit" ? S.uhrVor : S.vor) }', 'abstand: S.ziel === "andereseit" ? S.uhrVor : S.vor }', A, 'Werte, Insulin'],
  ['Pumpenuhr: Weg verwechselt', N, 'S.zeitVon === "pumpenuhr" ? "einstellungen" : "hinweis"', '"einstellungen"', A, 'Neue Uhrzeit'],
  ['Notiz mit Leerzeichen am Rand', N, 'const text = S.notiztext.trim();', 'const text = S.notiztext;', A, 'Notizen'],
  ['Art ausblenden verkehrt herum', N, 'zeigen: W.artenWeg.includes(w)', 'zeigen: !W.artenWeg.includes(w)', A, 'Notizen'],
  ['iPhone wechselt die Farben, und es geht hinüber', V, 'const ANZIEHEN = () => kleide();', 'const ANZIEHEN = () => { kleide(); schreibe("aussehen_setzen", { modus: "dunkel" }); };', A, 'Tag, Hinweis'],
  ['Neues Aussehen kommt nicht an', V, '  A = { ...eigenes.aussehen };\n', '', A, 'Tag, Hinweis'],
  ['Haken bei „Meins steht nicht hier“ weg', N, 'if (x.insulin || !S.insulin?.startsWith("Meins")) S.insulin = x.insulin;', 'S.insulin = x.insulin;', A, 'Einrichtung'],
  ['Suche: eigener Merker', N, '  S.nichtda = !!x?.nicht_gefunden && !["wert", "tief", "hoch", "waermt"].includes(STAND.zucker.zustand);', '  S.nichtda ||= !!x?.nicht_gefunden;', A, 'Senden'],
  ['Teilen im Menü: Blatt bleibt', N, 'if (S.blatt === "laden") S.blatt =', 'if (S.blatt === "nie") S.blatt =', A, 'Senden'],
  // Sichern und herstellen
  ['Gesichert wird bei jedem Stand', N, 'if (!immer && ohneUm(inhalt) === GESICHERT) return;', '', R, 'Zehn'],
  ['Nur Fenster ohne Rückfrage gesichert', N, "if (!f?.ja) return null;", 'if (!f?.ja || f.tu === "dosis") return null;', S, 'Neu laden an'],
  ['Nach dem Neustart neue Nummern', N, '  S.teile = { ...S.teile, ...teile };\n', '', S, 'Auftrag kam nie an'],
  ['Uhrzeitwahl nicht wiederhergestellt', N, "if (i.blatt === \"zeit\") fuelleUhrzeitwahl(i, ziel, zahl, vor);", '', S, 'Neu laden an'],
  ['Sekunden nach dem Neustart weg', N, '  S.um = sekunden(Z.dosis_zeit) ??', '  S.um = null; if (0) S.um = sekunden(Z.dosis_zeit) ??', A, 'Umstellung'],
  ['Zeitzone nach dem Neustart weg', N, 'const mitZeitzonen = () => { if (Object.keys(eigene).length)', 'const mitZeitzonen = () => { if (false)', R, 'Vor der Landung'],
  ['Nach dem Neustart gewinnt die Zeitzone eines alten Eintrags', N, 'versatzAus(text) !== abstandUm(ganzeMinute(text), null)', 'versatzAus(text) !== hier(ganzeMinute(text))', R, 'Dieselbe Minute'],
  ['Pumpenuhr nach dem Neustart verstellt', N, 'vor: hier(JETZT) - F.pumpe_abstand, vorStart', 'vor: 0, vorStart', R, 'Uhr der Pumpe'],
  ['Eigener Fehler: Eingabe bleibt', N, 'if (offen) schicke({ name: "sicherung_verwerfen", inhalt: { folge: FOLGE, warum: "zeichnen" } });', '', S, 'Fehler beim Zeichnen'],
  ['Fehlermeldung verrät Getipptes', N, "`${e?.name ?? \"Fehler\"} ", "`${e?.message} ${e?.name ?? \"Fehler\"} ", S, 'Fehler beim Zeichnen'],
  ['Lebenszeichen fehlt', N, 'requestAnimationFrame(() => schreibe("gezeichnet"', 'if (n.anlass === "laden") requestAnimationFrame(() => schreibe("gezeichnet"', R, 'Zehn'],
  ['Zeitzone springt: Rest des Blatts wandert mit', N, '  W.offen = WARTE.danach ?? null;      // seine', '  W.offen = null;      // seine', R, 'Minuten vergehen'],
  ['Uhr läuft beim Warten nicht weiter', N, 'W.offen = (WARTE ?? GESCHEITERT)?.danach ?? null;', 'W.offen = null;', R, 'Minuten vergehen'],
  ['Schon gespeicherter Pumpen-Teil bleibt offen', N, '  leereErledigtes(erledigt);\n', '', G, 'Pumpen-Teil'],
  ['Schon gespeichertes Lieblingsessen bleibt offen', N, 'if (erledigt.includes("lieblingsessen")) {', 'if (false) {', G, 'Lieblingsessen'],
  ['Fehlende Uhrzeit wird still „Jetzt“', N, 'if (sichtbar && !(sichtbar in Z)) throw Error("Uhrzeit fehlt");', '', G, 'Eingabe passt'],
  ['laden geht nie ein zweites Mal hinüber', N, 'if (sichtbar >= 15) zumKern(l.text);', '', S, 'Erste Antwort'],
  ['Spätes ok zu „Nicht gespeichert“ zählt nicht', N, 'if (GESCHEITERT && S.nochmal', 'if (false && S.nochmal', S, 'Der Auftrag lag'],
  ['Pen nach dem Neustart vergessen', N, 'womit: s.pen ?? null', 'womit: null', S, 'Speichern scheitert'],
  ['„Nochmal“: Pen fällt in einer Kette weg', N, 'frageGescheitert(f, w.w ?? S.pen);', 'frageGescheitert(f, w.w);', K, 'Korrektur mit dem Pen'],
  ['„Nochmal“: Uhrzeit wird jetzt', N, '  S.um = sekunden(Z.dosis_zeit) ??', '  S.um = GENAU(); if (0) S.um = sekunden(Z.dosis_zeit) ??', K, 'Mahlzeit mit der Pumpe'],
  ['„Nochmal“: Gramm aus dem falschen Feld', N, 'kh: "kh", dosis: "dosis", spaeter', 'kh: "dosis", dosis: "dosis", spaeter', K, 'Mahlzeit mit der Pumpe'],
  ['Knöpfe zählen mit der Uhr des iPhones', 'regeln.js', /performance\.now\(\)/g, 'Date.now()', S, 'Uhr springt']
];

if (process.argv[1] && fileURLToPath(import.meta.url).toLowerCase() === process.argv[1].toLowerCase()) {
  const merkdatei = schalter('merk'), merk = merkdatei && existsSync(merkdatei) ? JSON.parse(readFileSync(merkdatei, 'utf8')) : {}, ende = Date.now() + 1000 * (schalter('zeit') ?? 1e6);
  const texte = Object.fromEntries([V, N, 'regeln.js'].map(d => [d, readFileSync(join(hier, '..', d), 'utf8').replace(/\r\n/g, '\n')]));
  let schlecht = 0;
  for (const [name, datei, alt, neu, pruefung, fall, datei2, alt2, neu2] of M) {
    if (nur && !name.includes(nur) || name in merk) continue;
    if (typeof alt === 'string' && texte[datei].split(alt).length !== 2) { console.log(`STELLE ${texte[datei].split(alt).length - 1} Mal: ${name}`); schlecht++; continue; }
    if (Date.now() > ende) continue;
    const ordner = mkdtempSync(join(tmpdir(), 'mutant-'));
    if (datei2 && texte[datei2].split(alt2).length !== 2) { console.log(`ZWEITE STELLE fehlt: ${name}`); schlecht++; continue; }
    const statt = { [datei]: texte[datei].replace(alt, () => neu) };
    if (datei2) statt[datei2] = (statt[datei2] ?? texte[datei2]).replace(alt2, () => neu2);
    for (const [d, t] of Object.entries(baueApp(statt))) writeFileSync(join(ordner, d), t);
    const p = spawn(process.execPath, [join(hier, pruefung + '.mjs'), fall], { env: { ...process.env, APP_SEITE: ordner } });
    let t = ''; p.stdout.on('data', d => { t += d; }); p.stderr.on('data', d => { t += d; });
    const uhr = setTimeout(() => p.kill(), 60000), code = await new Promise(r => p.on('close', r)); clearTimeout(uhr);
    rmSync(ordner, { recursive: true, force: true });
    const lief = /(\d+) bestanden, (\d+) Fehler/.exec(t);
    // Es zählt, was die Prüfung sagt. Der Ausgang fehlt, wenn sie am Ende an der Zeitgrenze hing
    if (lief && +lief[2] > 0) merk[name] = t.split('\n').find(z => /FEHLER/.test(z))?.trim() ?? 'rot'; else { schlecht++; console.log(`NICHT BEMERKT ${name}: ${lief?.[0] ?? t.slice(-200)}`); }
    if (merkdatei) writeFileSync(merkdatei, JSON.stringify(merk, null, 1));
  }
  console.log(`${Object.keys(merk).length} von ${M.length} bemerkt`);
  process.exitCode = schlecht ? 1 : 0;
}
