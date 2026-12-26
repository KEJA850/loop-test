import { beweis } from './lauf.mjs';
await beweis('Erster Tag: Daten nennt ein Sendedatum, das es nicht gab', `
lage("leer");k("tab","daten");const t=txt();pruefe("Situation 'Erster Tag, noch keine Einträge'","noch nie gesendet, 1 Tag",t.match(/Zuletzt gesendet.*?Bitte/)[0]+" | "+t.match(/Zeitraum.*?Bewertungen/)[0],!/21\\. Dezember/.test(t)&&!/5 Tage/.test(t));`);
