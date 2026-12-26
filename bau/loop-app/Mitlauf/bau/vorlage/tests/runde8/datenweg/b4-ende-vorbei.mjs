import { beweis } from './lauf.mjs';
await beweis('„Weniger“ für 2 Stunden, nach 1 h 20 schon beendet, gemerkt erst nach dem geplanten Ende', `
  k("eintragen"); k("art", "Pumpe"); k("pumpe", "Weniger"); tipp("0"); k("feld", "dauer"); tipp("2"); k("zeit", "eintrag"); for (let i = 0; i < 3; i++) k("vor", "+60"); k("zeitok"); k("fragen"); k("ja");
  W.eintraege.find(e => e.id > 10).eingabe = JETZT - 180;            // schon um 09:41 eingetragen
  const id = W.eintraege.find(e => e.id > 10).id;
  const heute = !!q("laeuft"); k("oeffne", id); const eintragBlatt = T.querySelector(".blatt").innerText.replace(/\\s+/g, " "), imEintrag = /[Vv]orzeitig beendet/.test(eintragBlatt);
  k("loeschen"); k("ja"); k("eintragen"); k("art", "Pumpe"); k("pumpe", "Weniger"); tipp("0"); k("feld", "dauer"); tipp("1,33"); k("zeit", "eintrag"); for (let i = 0; i < 3; i++) k("vor", "+60"); k("zeitok");
  const neu = q("fragen").disabled ? txt().match(/Die Dauer geht[^.]*\\./)?.[0] : "geht";
  pruefe("Ein Weg, das echte Ende 11:01 einzutragen", "Knopf auf Heute, im Eintrag oder neu mit 1,33 h", JSON.stringify({ heute, imEintrag, eintragBlatt, neu }), heute || imEintrag || neu === "geht");
`);
