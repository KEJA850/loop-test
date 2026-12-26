// Sie bestätigt nur, was schon stimmt. neuerStand hält das für eine Berichtigung und gibt der Zeit seit der letzten Änderung den alten Wert zurück.
// node b1-nur-bestaetigt.mjs [vorlage.html] [Ordner loop-auswertung]     Ausgang 1 = Fehler da, 0 = weg
import { klicke, python } from './gemeinsam.mjs';
const faelle = {
  '1. Pumpe geht seit gestern 1 Stunde vor (richtig notiert). Reise: Hinweis „Neue Uhrzeit am iPhone“, „Nein, eine andere“, Uhrzeit der Pumpe unverändert übernommen':
    `lage("normal"); k("tab","einstellungen"); k("pumpenuhrblatt"); k("pumpenuhr","nein"); k("vor","-60"); k("zeitok"); k("vor","0"); k("vor","+1440"); k("zeitok"); const vorher = datenDatei();
     W.lage="sommer"; k("tab","heute"); k("pumpenuhr","nein"); k("zeitok"); r = { vorher, nachher: datenDatei(), text: txt().slice(0, 150) };`,
  '2. Pumpe seit gestern wieder gleich wie das iPhone (richtig notiert). Heute in den Einstellungen nochmal „Ja, dieselbe“, Vorgabe „Jetzt“ übernommen':
    `lage("normal"); k("tab","einstellungen"); k("pumpenuhrblatt"); k("pumpenuhr","nein"); k("vor","-60"); k("zeitok"); k("vor",String(JETZT - TESTBEGINN)); k("zeitok"); k("pumpenuhrblatt"); k("pumpenuhr","ja"); k("vor","+1440"); k("zeitok"); const vorher = datenDatei();
     k("pumpenuhrblatt"); k("pumpenuhr","ja"); k("zeitok"); r = { vorher, nachher: datenDatei(), text: txt().slice(0, 150) };`,
  // Derselbe Weg ist auch das gewollte Berichtigen. In Ordnung ist es darum, wenn die Rückfrage sagt, dass für die Zeit davor wieder 10 g gelten
  '3. 8 g je IE seit gestern (richtig notiert). Heute dieselbe Zahl nochmal mit „Jetzt“ gespeichert. Sagt die Rückfrage, dass davor wieder 10 g gelten?':
    `lage("normal"); k("tab","einstellungen"); k("werteblatt"); k("wert","Kohlenhydrate zu Insulin"); tipp("8"); k("zeit","wert"); k("vor","+1440"); k("zeitok"); k("wertspeichern"); k("ja"); const vorher = datenDatei();
     k("wert","Kohlenhydrate zu Insulin"); k("zeit","wert"); k("zeitok"); k("wertspeichern"); const frage = T.querySelector(".frage").innerText.replace(/\\s+/g," "); k("ja"); r = { vorher, nachher: datenDatei(), text: frage };`
};
let schlecht = 0;
for (const [name, weg] of Object.entries(faelle)) { const w = await klicke(weg), p = python('b1_vergleich.py', w); console.log(`${name}\n  Die App sagt: ${w.text}\n${p.text}`); if (p.aus && !(name[0] === '3' && /10 g/.test(w.text))) schlecht++; }
process.exit(schlecht ? 1 : 0);
