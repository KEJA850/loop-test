import { beweis } from './lauf.mjs';
await beweis('Verzögerter Bolus abgebrochen, danach die Uhrzeit der Dosis berichtigt', `
  k("eintragen"); tipp("60"); k("feld", "dosis"); tipp("6"); k("verz"); tipp("3"); k("feld", "std"); tipp("2"); k("zeit", "eintrag"); k("vor", "+60"); k("vor", "+60"); k("zeitok"); k("fragen"); k("ja"); await w(500); k("fertig");
  const id = W.eintraege.find(e => e.id > 10).id, da = () => datenDatei().eintraege.find(e => e.id === String(id));
  k("oeffne", id); k("abbruch"); k("zeit", "abbruch"); k("vor", "+60"); k("zeitok"); tipp("4,5"); k("abbruchok");
  const a = da();
  k("oeffne", id); k("aendern"); k("zeit", "eintrag"); k("vor", "+60"); k("zeitok"); k("fragen"); const frage = txt().match(/Änderung speichern\\?.*/)[0]; k("ja");
  const b = da(), um = "2026-12-23T11:41:00"+ZONE;
  pruefe("Abbruch nach dem ersten Speichern", um, a.verzoegert.abgebrochen, a.verzoegert.abgebrochen === um);
  pruefe("Dosis begann schon um 09:41 statt 10:41, der Abbruch war weiter um 11:41", um + " und 2 h, oder die Rückfrage nennt den neuen Abbruch", b.zeit + " " + JSON.stringify(b.verzoegert) + " | " + frage, b.verzoegert.abgebrochen === um || /[Aa]bgebrochen/.test(frage));
`);
