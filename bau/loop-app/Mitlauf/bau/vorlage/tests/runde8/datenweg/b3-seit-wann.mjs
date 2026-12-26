import { beweis } from './lauf.mjs';
await beweis('„Gewechselt um“ und „Seit wann ist das so?“ falsch gewählt: Lässt sich das berichtigen?', `
  const zumBlatt = b => { S = start({ ansicht: "einstellungen" }); zeichne(); k(b); };
  zumBlatt("insulinblatt"); k("insulin", "Fiasp"); k("zeitok"); k("ja");                              // „Jetzt“ steht voreingestellt da, gewechselt hat sie gestern
  zumBlatt("insulinblatt"); k("insulin", "Fiasp"); let geht = !!q("zeitok"); if (geht) { k("vor", "+1440"); k("zeitok"); k("ja"); }
  const i = datenDatei().insulin.at(-1); pruefe("Insulin: nochmal auf Fiasp getippt, um „gestern“ zu wählen", "Fiasp ab 2026-12-22T12:41", geht ? JSON.stringify(i) : "es passiert nichts, " + JSON.stringify(i), i.name === "Fiasp" && i.ab.startsWith("2026-12-22T12:41"));
  zumBlatt("pumpenuhrblatt"); k("pumpenuhr", "nein"); k("vor", "-60"); k("zeitok"); k("zeitok");         // Pumpe 1 h vor, „Jetzt“ steht voreingestellt da, es ist seit gestern so
  const eins = datenDatei().pumpenuhr.at(-1);
  zumBlatt("pumpenuhrblatt"); k("pumpenuhr", "nein"); k("zeitok"); geht = !!q("zeitok"); if (geht) { S.vor = 1440; zeichne(); k("zeitok"); }
  const u = datenDatei().pumpenuhr.at(-1); pruefe("Uhr: nochmal „Nein, eine andere“ mit derselben Uhrzeit, um „gestern“ zu wählen", "abstand 120 ab 2026-12-22T12:41", (geht ? "" : "fragt nicht seit wann, ") + JSON.stringify(u), u.abstand === eins.abstand && u.ab.startsWith("2026-12-22T12:41"));
`);
