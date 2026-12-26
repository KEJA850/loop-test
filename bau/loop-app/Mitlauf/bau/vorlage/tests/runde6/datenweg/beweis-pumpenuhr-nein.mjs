// „Nein, eine andere“ bei der Uhr der Pumpe: Niemand fragt, welche Zeit sie zeigt. In der Datei steht trotzdem ein genauer Abstand.
// node beweis-pumpenuhr-nein.mjs [vorlage.html]     Ausgang 1 = Fehler da
import { laufe } from './hilfe.mjs';
const r = await laufe(`const vorher = datenDatei().pumpenuhr; k('tab','einstellungen'); k('pumpenuhrblatt'); k('pumpenuhr','nein');
 return { vorher, blatt: S.blatt, frage: !!S.frage, meldung: S.meldung, uhr: datenDatei().pumpenuhr, iphone: datenDatei().erstellt.slice(-6) };`);
const neu = r.uhr.at(-1), gefragt = r.blatt || r.frage, geraten = !gefragt && neu.abstand !== r.vorher.at(-1).abstand;
console.log('  iPhone', r.iphone, ', vorher', JSON.stringify(r.vorher.at(-1)), '\n  nach „Nein“:', JSON.stringify(neu), '\n  Nachfrage, wie spät es an der Pumpe ist:', gefragt ? 'ja' : 'nein, nur „' + r.meldung + '“');
console.log(geraten ? 'FEHLER DA: Der Abstand 0 ist erfunden, alle Uhrzeiten der Werte rutschen um 1 Stunde.' : 'WEG'); process.exitCode = geraten ? 1 : 0;
