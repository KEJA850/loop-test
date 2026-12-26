// Gesendet, dann ist es morgen: Nichts Neues darf nicht als neu dastehen. Bisher steckte „Heute“ und „Gestern“ im Eintrag, und um Mitternacht war damit alles geändert
import { beweis } from './gemein.mjs';
await beweis('Neu seitdem, am nächsten Tag', `
const steht=()=>{S=start({ansicht:"daten"});zeichne();const t=txt();return (t.match(/Zuletzt gesendet (.*?) Neu seitdem (.*?) Bitte/)||["","?","?"]).slice(1)};
const weiter=tage=>{if(typeof uhrGeht==="function")uhrGeht(JETZT+tage*1440);else for(let i=0;i<tage;i++)W.eintraege.forEach(e=>e.tag=e.tag==="Heute"?"Gestern":"Vorgestern")};
lage("normal");k("tab","verlauf");k("besonders","Gestern");k("tab","daten");const alle=()=>W.eintraege.length;TU.gesendet("Nachrichten");const a=steht();pruefe("gleich nach dem Senden","heute, 12:41, nichts",a.join(" / "),a[0]==="heute, 12:41"&&a[1]==="nichts");
for(const n of [1,3]){weiter(n);const b=steht();pruefe((n===1?"einen Tag":"vier Tage")+" später, nichts eingetragen","am 23. Dezember, nichts",b.join(" / ")+" bei "+alle()+" Einträgen",b[0]==="am 23. Dezember"&&b[1]==="nichts")}
S=start();zeichne();k("eintragen");tipp("45");k("feld","dosis");tipp("4");k("fragen");k("ja");fertig();const c=steht();pruefe("dann eine Mahlzeit eingetragen","1 Eintrag",c.join(" / "),c[1]==="1 Eintrag");
`);
