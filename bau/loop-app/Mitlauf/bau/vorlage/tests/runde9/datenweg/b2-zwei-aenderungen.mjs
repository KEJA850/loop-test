// Dritter Wert mit falschem „Gilt seit“ vor der letzten Änderung, danach berichtigt: Die App stellt nur EINEN Stand davor wieder her, nicht den Verlauf.
// node b2-zwei-aenderungen.mjs [vorlage.html] [Ordner loop-auswertung]     Ausgang 1 = Fehler da, 0 = weg
import { klicke, python } from './gemeinsam.mjs';
const w = await klicke(`lage("normal"); k("tab","einstellungen"); k("werteblatt"); const n = "Kohlenhydrate zu Insulin", setze = (zahl, ...wann) => { k("wert", n); if (zahl) tipp(zahl); k("zeit","wert"); wann.forEach(x => k("vor", x)); k("zeitok"); k("wertspeichern"); k("ja"); };
  setze("8", "+60"); const vorher = datenDatei();              // 10 g seit Testbeginn, 8 g seit 11:41
  setze("7", String(JETZT - TESTBEGINN));                      // neuer Wert 7 g, aus Versehen „Testbeginn“
  setze("", "0"); r = { vorher, nachher: datenDatei() };`);       // berichtigt auf „Jetzt“
const p = python('b1_vergleich.py', w); console.log('10 g seit Testbeginn, 8 g seit 11:41. Dann 7 g mit „Testbeginn“ statt „Jetzt“, gleich darauf auf „Jetzt“ berichtigt. Vor 12:41 muss alles sein wie davor:\n' + p.text);
console.log('  In der Datei: ' + w.nachher.werte.filter(x => x.name.startsWith('Kohlen')).map(x => `${x.zeilen[0][1]} g ab ${x.ab.slice(8, 10)}.${x.ab.slice(5, 7)}. ${x.ab.slice(11, 16)}`).join(', ')); process.exit(p.aus);
