// Letzte Datei gesendet, danach noch etwas geändert: Merkt „Test beenden“ es, und zählt „Neu seitdem“ es?
// node beweis-neu-seitdem.mjs [vorlage.html]     Ausgang 1 = Fehler da
import { laufe } from './hilfe.mjs';
const r = await laufe(`const aus = [];
 const pruef = async (n, f) => { W = welt(); S = start(); zeichne(); kf('tab','daten'); kf('testende'); kf('vorbereiten'); await w(1300); kf('gesendet','Nachrichten'); if (S.blatt) kf('abbrechen');
   const a = JSON.stringify(datenDatei()); f(); kf('tab','daten'); const neu = neuSeitdem(); kf('testende'); aus.push({ n, anders: JSON.stringify(datenDatei()) !== a, ende: W.ende, neu }); };
 await pruef('nichts geändert', () => {});
 await pruef('Uhr der Pumpe umgestellt vor 1 h', () => { kf('tab','einstellungen'); kf('pumpenuhrblatt'); kf('pumpenuhr','ja'); kf('vor','+60'); kf('zeitok'); });
 await pruef('Insulin gewechselt', () => { kf('tab','einstellungen'); kf('insulinblatt'); kf('insulin','Fiasp'); kf('zeitok'); kf('ja'); });
 await pruef('Wert geändert', () => { kf('tab','einstellungen'); kf('werteblatt'); kf('wert','Kohlenhydrate zu Insulin'); tipp('7'); kf('zeit','wert'); kf('zeitok'); kf('wertspeichern'); kf('ja'); if (S.blatt) kf('blattzurueck'); });
 await pruef('Eintrag gelöscht', () => { kf('tab','verlauf'); kf('oeffne','3'); kf('loeschen'); kf('ja'); });
 await pruef('besonderer Tag', () => { kf('tab','verlauf'); kf('besonders','Heute'); });
 return aus;`);
let f = 0; for (const x of r) { const a = x.anders && x.ende > 0, b = x.anders && x.neu === 'nichts'; f += a || b; console.log(`  ${x.n}: Datei wäre ${x.anders ? 'anders' : 'gleich'}, „Letzte Datei senden“ ${x.ende ? 'bleibt abgehakt' : 'ist wieder offen'}, „Neu seitdem: ${x.neu}“${a || b ? '   <- falsch' : ''}`); }
console.log(f ? 'FEHLER DA' : 'WEG'); process.exitCode = f ? 1 : 0;
