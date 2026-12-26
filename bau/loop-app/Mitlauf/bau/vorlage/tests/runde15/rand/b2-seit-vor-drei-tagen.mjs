// Ab dem dritten Tag zurück steht nirgends ein Datum, nur „vor 37 Tagen“. Dazu falsches Deutsch: „seit vor 3 Tagen“, „Ab vor 3 Tagen gilt dann wieder“
import { beweis } from './lauf.mjs';
await beweis('Zeiten, die mehr als zwei Tage zurückliegen', `
const tage=n=>{for(let i=0;i<n;i++)k("vor","+1440")},kaputt=/(seit|ab) vor \\d+ Tagen/i,datum=/\\d{1,2}\\. ?(Dezember|12\\.)/;
lage("normal");k("tab","einstellungen");k("insulinblatt");k("insulin","Lyumjev");tage(3);
const rad=T.querySelector(".zeitwahl b").innerText.replace(/\\s+/g," ");pruefe("Rad „Gewechselt um“ nennt den Tag so, dass sie ihn im Kalender findet","20. Dezember","nur „"+rad+"“",datum.test(rad));
k("zeitok");k("ja");S.meldung="";zeichne();const zeile=T.querySelector('[data-tu=insulinblatt]').innerText.replace(/\\s+/g," ");pruefe("Einstellungen, Insulin in der Pumpe","seit 20. Dezember, 12:41",zeile,!kaputt.test(zeile));
k("werteblatt");k("wert","Korrekturfaktor");tipp("50");k("zeit","wert");tage(3);k("zeitok");k("wertspeichern");k("ja");k("wert","Korrekturfaktor");k("zeit","wert");k("zeitok");k("wertspeichern");
const f=S.frage.text.replace(/<[^>]*>/g," ");pruefe("Rückfrage beim Berichtigen","Ab 20. Dezember, 12:41 gilt dann wieder: 45 mg/dL",f.match(/[^ ]* vor \\d+ Tagen.*/)?.[0]||f,!kaputt.test(f));
`);
