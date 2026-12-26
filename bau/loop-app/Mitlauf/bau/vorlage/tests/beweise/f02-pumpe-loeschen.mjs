import { beweis } from './lauf.mjs';
await beweis('Falsche Pumpenänderung gelöscht, die echte Pause davor bleibt trotzdem beendet', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","60");k("zeitok");k("fragen");k("ja");
pruefe("Vorher: Pause läuft","Pumpe pausiert seit 11:41",laufend()?name(laufend())+" "+spanne(laufend()):"nichts läuft",laufend()?.art==="Pausiert");
k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("1,5");k("feld","dauer");tipp("1");k("fragen");k("ja");
const falsch=W.eintraege[0].id;k("oeffne",falsch);k("loeschen");k("ja");
const p=W.eintraege.find(e=>e.art==="Pausiert");
pruefe("Seite Heute nach dem Löschen",'"Pumpe pausiert seit 11:41" mit Knopf "Läuft wieder"',T.querySelector(".pumpenstand")?.innerText||"keine Zeile zur Pumpe",/pausiert seit 11:41/.test(txt()));
pruefe("Gespeicherte Pause","offen, seit 11:41",spanne(p),p.bis==null);`);
