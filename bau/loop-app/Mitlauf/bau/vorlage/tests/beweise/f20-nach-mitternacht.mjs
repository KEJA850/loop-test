// Dieselbe Vorlage, nur die feste Uhr steht auf 00:10 statt 12:41 (die drei Beispieleinträge von heute sind entfernt, sie lägen in der Zukunft).
import { readFileSync, writeFileSync, rmSync } from 'node:fs'; import { join } from 'node:path'; import { hier, standard } from './chrome.mjs';
const v = readFileSync(process.argv[2] || standard, 'utf8'), alt = 'let JETZT = 12 * 60 + 41'; if (!v.includes(alt)) { console.log('Stelle mit der Uhr nicht gefunden'); process.exit(2); }
const datei = join(hier, 'vorlage-0010.html'); writeFileSync(datei, v.replace(alt, 'let JETZT = 10')); process.argv[2] = datei; process.on('exit', () => rmSync(datei, { force: true }));
const { beweis } = await import('./lauf.mjs');
await beweis('Kurz nach Mitternacht verschwindet die letzte Dosis von der Seite Heute', `
W=welt();W.eintraege=W.eintraege.filter(e=>abs(e)<0);S=start();zeichne();
dosis("45","4");k("zeit","eintrag");k("vor","15");k("zeitok");k("fragen");k("ja");k("fertig");
const h=T.querySelector(".unterzeile").innerText,iob=T.querySelector(".aktiv b").innerText;
pruefe("4,0 IE um 23:55 eingetragen, jetzt ist 00:10. Letzte Einträge auf Heute","die Dosis von gestern, 23:55",h+" (daneben: Insulin wirkt noch "+iob+")",/23:55/.test(T.querySelector(".inhalt").innerText));
pruefe("Hinweis Ob ein Bolus lief, zeigt deine Pumpe","steht da",/zeigt deine Pumpe/.test(h)?"steht da":"fehlt",/zeigt deine Pumpe/.test(h));
pruefe("Strich für die Dosis in der Kurve der letzten sechs Stunden","da",T.querySelectorAll('.kurve line[stroke="var(--du)"]').length+" Striche",T.querySelectorAll('.kurve line[stroke="var(--du)"]').length>0);
k("tab","verlauf");pruefe("Im Verlauf steht sie","ja",/23:55/.test(txt())?"ja":"nein",/23:55/.test(txt()));`);
