// „4“ statt „4,0“ oder „0,9“ statt „0,90“ ist dieselbe Zahl. Die Vorlage vergleicht den getippten Text und hält es für etwas Neues.
// node b3-gleiche-zahl-anders-getippt.mjs [vorlage.html] [Ordner loop-auswertung]     Ausgang 1 = Fehler da, 0 = weg
import { klicke, python } from './gemeinsam.mjs'; let schlecht = 0;
const a = await klicke(`lage("normal"); k("tab","verlauf"); k("oeffne",1); k("aendern"); k("feld","dosis"); tipp("4"); k("fragen"); k("ja"); const e = datenDatei().eintraege.find(x => x.id === "1"); r = { meldung: T.querySelector(".fertig")?.innerText, frueher: e.frueher.length, gleich: e.frueher.length ? JSON.stringify({ ...e, frueher: 0 }) === JSON.stringify({ ...e.frueher[0].stand, frueher: 0 }) : true, neu: (k("tab","daten"), txt().match(/Neu seitdem .{0,12}/)[0]) };`);
const f1 = a.frueher > 0; if (f1) schlecht++; console.log(`${f1 ? 'FEHLER' : 'ok    '} Eintrag von 10:42 mit 4,0 IE geöffnet, 4 IE getippt, gespeichert\n   erwartet:  „Nichts geändert.“, kein alter Stand\n   geliefert: „${a.meldung}“, ${a.frueher} alter Stand${a.frueher && a.gleich ? ' mit genau denselben Angaben' : ''}`);
const w = await klicke(`lage("normal"); k("tab","einstellungen"); k("werteblatt"); const vorher = datenDatei(); const setze = (zahl, wann) => { k("wert", "Basalrate"); tipp(zahl); k("zeit","wert"); k("vor", wann); k("zeitok"); k("wertspeichern"); k("ja"); };
  setze("0,9", String(JETZT - TESTBEGINN)); setze("0,90", "0"); r = { vorher, nachher: datenDatei() };`);
const p = python('b1_vergleich.py', w); if (p.aus) schlecht++; console.log(`${p.aus ? 'FEHLER' : 'ok    '} Basalrate 0,9 mit „Testbeginn“ statt „Jetzt“ gespeichert, dann als 0,90 auf „Jetzt“ berichtigt. Vor 12:41 muss 0,80 gelten\n${p.text}`);
process.exit(schlecht ? 1 : 0);
