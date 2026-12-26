// „Läuft wieder“ vergessen, dann zwei verzögerte Boli. Beim Nachholen sagt die Rückfrage „fällt der Hinweis damit weg“, im Eintrag steht aber weiter „Noch offen“
import { beweis } from './gemein.mjs';
await beweis('„fällt der Hinweis damit weg“, obwohl noch etwas offen ist', `
leer();pausiert(um(9,1));mahl("60","6",um(11,1),{verz:["3","4"]});fertig();const a=neuest().id;mahl("45","5",um(12,1),{verz:["2","2"]});fertig();
const f=wieder(um(9,31)),satz=(f.match(/(Beim Eintrag|Bei den Einträgen)[^/]*fällt der Hinweis damit weg\\./)||[""])[0];oeffne(a);const t=bl(),offen=(t.match(/Noch offen:[^.]*\\.[^.]*\\./)||[""])[0];S=start();zeichne();
pruefe("Pause 09:01, Boli 11:01 und 12:01, dann „Läuft wieder“ seit 09:31","Steht im Eintrag 11:01 danach noch „Noch offen“, darf die Rückfrage nicht sagen, der Hinweis falle weg","Rückfrage: „"+satz+"“ | Eintrag 11:01: „"+offen+"“ | Heute: "+(/Abbruch noch eintragen/.test(txt())?"Marke „Abbruch noch eintragen“":"keine Marke"),!(satz.includes("11:01")&&offen));
`);
