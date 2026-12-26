// Prüft die Prüfungen: baut absichtliche Fehler in die neuen Bildschirme ein. Jeder muss auffallen. node mutanten.mjs [nurzaehlen]
import { spawn } from 'node:child_process'; import { mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs'; import { tmpdir } from 'node:os'; import { join, dirname } from 'node:path'; import { fileURLToPath, pathToFileURL } from 'node:url';
const hier = dirname(fileURLToPath(import.meta.url)), quelle = n => readFileSync(join(hier, n), 'utf8'), seite = quelle('../vorlage.html');
const M = [
  ['Abbrechen verwirft nicht', 'essenzurueck: () => { [S.tempo, S.essvor, S.tempoAuto] = S.essAlt || ["normal", 0]; ', 'essenzurueck: () => { '],
  ['Essenszeit ohne Grenze', 'S.essvor = Math.min(60, Math.max(-60, S.essvor + +w))', 'S.essvor = S.essvor + +w'],
  ['Nur Essen bekommt Essenszeit', 'essvor: s.art === "Mahlzeit" ? s.essvor : undefined', 'essvor: s.essvor'],
  ['Lieblingsessen: Dosis im Gramm-Feld', 'feld: S.art === "Mahlzeit" ? "dosis" : "kh"', 'feld: "kh"'],
  ['Name wird als Code gelesen', '.replace(/[&<>"\']/g, c => `&#${c.charCodeAt(0)};`)', ''],
  ['Falsches Lieblingsessen gelöscht', 'W.fav.filter(x => x.id !== S.favid)', 'W.fav.filter(x => x.id === S.favid)'],
  ['6 statt 60 möglich', 'w < 10 || w > 600', 'w < 1 || w > 600'],
  ['Tief warnt zu spät', '!daneben && w < 70 ?', '!daneben && w < 52 ?'],
  ['Alter Fingertest zählt', 't - abs(e) <= 15', 't - abs(e) <= 150'],
  ['Bluetooth aus, Wert bleibt', '["alt", "bluetooth", "gesperrt", "waermt"].includes(W.lage);', '["alt", "gesperrt", "waermt"].includes(W.lage);'],
  ['Pfeil falsch', 'steigt: "↗", vergessen', 'steigt: "↘", vergessen'],
  ['HOCH heißt unter', 'a: `Über dem Messbereich', 'a: `Unter dem Messbereich'],
  ['Vergleich trotz falscher Uhr', 'IST("unklar") || IST("uhr_falsch") ? "unklar"', 'IST("unklar") ? "unklar"'],
  ['In Dateien gilt als gesendet', 'if (S.ausEnde && w !== "Dateien") { W.ende', 'if (S.ausEnde) { W.ende'],
  ['Warnung vor Löschen fehlt', `st < 2 ? '<p class="hinweis">Lösch`, `st < 1 ? '<p class="hinweis">Lösch`],
  ['Bestätigt ohne Frage', 'bestaetigt: () => S.frage = {', 'bestaetigt: () => W.ende = 2, bestaetigtalt: () => S.frage = {'],
  ['Von und bis laufen auseinander', 'for (let k = i; k < i + n; k++) S.zeilen[k][0] = neu;', 'S.zeilen[i][0] = neu;'],
  ['Tagessumme falsch', '?? 1440) - x[0]) / 60, 0)', '?? 1400) - x[0]) / 60, 0)'],
  ['Alter Korrekturbereich angezeigt', '[...p].reverse().find(q => q[0][0] <= pumpenMin(JETZT))', 'p[0]'],
  ['Vergleich bleibt nach neuem Tempo', ' || s.tempo !== (e.tempo || "normal") || s.essvor !== (e.essvor || 0)', ''],
  ['Pumpenuhr: Abbrechen zählt als Ja', ', vmin: 0, max: JETZT - TESTBEGINN, blatt: "zeit" }); else Object.assign(S, { ziel: "andere"', ', vmin: 0, max: JETZT - TESTBEGINN, blatt: "zeit" }, W.pumpenuhr = { gleich: true, seit: 0, abstand: 60 }); else Object.assign(S, { ziel: "andere"'],
  ['Pumpenuhr in die falsche Richtung', 'abstand: neu }', 'abstand: abstandUm(JETZT) + vor }'],
  ['Traubenzucker wirkt normal', 'if (S.hypo && S.tempo === "normal") { S.tempo = "schnell";', 'if (S.hypo && S.tempo === "normal") {'],
  ['Messzeit ignoriert', 'const t = JETZT - S.vor; W.eintraege.unshift({ id: ++nr, eingabe: JETZT, typ: "Zucker"', 'const t = JETZT; W.eintraege.unshift({ id: ++nr, eingabe: JETZT, typ: "Zucker"'],
  ['Notiz gilt nach „Dateien“ als gesendet', 'else { W.geteilt = JETZT; W.standGesendet = endeStand(); W.notizen.forEach(n => n.neu = false);', 'else { W.geteilt = JETZT; } { W.standGesendet = endeStand(); W.notizen.forEach(n => n.neu = false);'],
  ['Geänderte Notiz gilt als gesendet', '{ ...neu, gesendet: n.gesendet || !n.neu })', '{ ...neu, neu: n.neu, gesendet: n.gesendet || !n.neu })'],
  ['Notiz still verworfen', 'S.blatt === "notiz" && notizAnders(S)', 'S.blatt === "notiz" && false'],
  ['Notiz mit falscher Uhrzeit', 'const neu = { text, zeit: t', 'const neu = { text, zeit: JETZT'],
  ['Notiz fehlt in der Datei', 'neu.length ? `\\nNEU SEIT', '0 ? `\\nNEU SEIT'],
  ['Schreibmarke springt', 'e.setSelectionRange(...marke);', ''],
  ['Leere Notiz möglich', 'data-tu="notizok" ${offen ? "disabled" : ""}', 'data-tu="notizok"'],
  ['Vergleich bleibt ohne Fingertest', 'e.finger === S.id && hatZahl(e)).forEach', 'false).forEach'],
  ['Lieblingsessen still verworfen', 'favStand(S) !== S.favAlt', 'false'],
  ['Ändern legt doppelt an', 'if (S.favid) W.fav = W.fav.map', 'if (0) W.fav = W.fav.map'],
];
const schief = M.filter(([, a]) => seite.split(a).length !== 2); if (schief.length) { schief.forEach(([n, a]) => console.log('Stelle nicht eindeutig:', n, seite.split(a).length - 1)); process.exit(2); }
console.log(M.length, 'absichtliche Fehler bereit'); if (process.argv[2] === 'nurzaehlen') process.exit(0);
const pruef = quelle('wege.js').split('\n').filter(z => /^const (out|q|k|txt|neu|dosis)=/.test(z)).join('\n') + '\n' + quelle('neues.js');
const lauf = html => new Promise(f => { const o = mkdtempSync(join(tmpdir(), 'mutant-')); writeFileSync(join(o, 'wege.js'), pruef); writeFileSync(join(o, 'v.html'), html); const p = spawn(process.execPath, [join(hier, 'wege.mjs'), pathToFileURL(join(o, 'v.html')).href, o.replaceAll('\\', '/')]); let t = ''; p.stdout.on('data', d => t += d); p.stderr.on('data', d => t += d); const uhr = setTimeout(() => p.kill(), 40000);
  p.on('close', () => { clearTimeout(uhr); try { rmSync(o, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 }); } catch {} let e; try { e = JSON.parse(t); } catch { return f(['Abbruch: ' + t.slice(0, 120)]); } f([...e.wege.fehler, ...e.fehler]); }); });
const ohne = await lauf(seite); if (ohne.length) { console.log('Schon ohne Fehler rot:', ohne); process.exit(1); }
// node mutanten.mjs 0 6 = erstes Sechstel
const [teil, von] = [+(process.argv[2] || 0), +(process.argv[3] || 1)], N = M.filter((_, i) => i % von === teil), rest = [...N]; let gut = 0; await Promise.all(Array.from({ length: +(process.env.GLEICHZEITIG || 4) }, async () => { while (rest.length) { const [n, a, b] = rest.shift(), f = await lauf(seite.replace(a, () => b)); if (f.length) gut++; console.log(f.length ? 'bemerkt      ' : 'NICHT BEMERKT', n, f.length ? '| ' + String(f[0]).slice(0, 70) : ''); } }));
console.log(`${gut} von ${N.length} bemerkt`); process.exit(gut === N.length ? 0 : 1);
