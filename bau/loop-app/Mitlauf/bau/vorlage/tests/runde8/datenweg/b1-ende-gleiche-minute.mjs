import { beweis } from './lauf.mjs';
await beweis('Pause mit „Läuft wieder“ beendet, später eine Umstellung nachgetragen, die in derselben Minute beginnt', `
  const eigene = () => datenDatei().pumpe.filter(p => +p.id > 10);
  k("eintragen"); k("art", "Pumpe"); k("pumpe", "Pausiert"); k("zeit", "eintrag"); for (let i = 0; i < 4; i++) k("vor", "+60"); k("zeitok"); k("fragen"); k("ja");
  k("laeuft"); for (let i = 0; i < 3; i++) k("vor", "+60"); k("zeitok"); k("ja");
  const vorher = eigene()[0];
  const alteZeit = JETZT - 180;                                     // sie hat „Läuft wieder“ schon um 09:41 getippt, nicht erst jetzt
  W.eintraege.find(e => e.typ === "Pumpe" && e.id > 10).endeEingabe = alteZeit;
  const damals = eigene()[0].ende_eingabe;
  k("eintragen"); k("art", "Pumpe"); k("pumpe", "Weniger"); tipp("0,4"); k("feld", "dauer"); tipp("1"); k("zeit", "eintrag"); for (let i = 0; i < 3; i++) k("vor", "+60"); k("zeitok"); k("fragen"); k("ja");
  const p = eigene().find(p => p.art === "pausiert");
  pruefe("Pause 08:41 bis 09:41, Ende um 09:41 eingetragen", "ende_eingabe " + damals, JSON.stringify(p), p.ende_eingabe === damals);
`);
