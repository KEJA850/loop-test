// Vorlage: Pause um 08:41 notiert, um 12:41 „Läuft wieder“ seit 09:11 getippt. Steht irgendwo in der Datei, dass das Ende erst um 12:41 kam?
// node beweis-pumpenende.mjs [vorlage.html]     Ausgang 1 = Fehler da
import { laufe } from './hilfe.mjs';
const r = await laufe(`k('eintragen'); k('art','Pumpe'); k('pumpe','Pausiert'); k('zeit','eintrag'); for (let i=0;i<4;i++) k('vor','+60'); k('zeitok'); k('fragen'); k('ja');
 W.eintraege[0].eingabe = JETZT - 240;                       // sie hat die Pause gleich notiert, um 08:41
 k('laeuft'); for (let i=0;i<4;i++) k('vor','+60'); for (let i=0;i<6;i++) k('vor','-5'); k('zeitok'); k('ja');
 return { p: datenDatei().pumpe.at(-1), jetzt: iso(JETZT) };`);
console.log(JSON.stringify(r.p)); const da = JSON.stringify(r.p).includes(r.jetzt);
console.log(da ? 'WEG: Die Zeit des Eintragens steht drin.' : `FEHLER DA: Das Ende 09:11 steht drin, aber nicht, dass sie es erst um ${r.jetzt.slice(11, 16)} eingetragen hat.`); process.exitCode = da ? 0 : 1;
