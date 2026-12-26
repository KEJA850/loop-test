// Pod ausgefallen, Pause notiert, dann mit dem Pen gespritzt: Die Rückfrage behauptet fest, was nur bei „Ja, mit der Pumpe“ stimmt.
import { beweis } from './gemein.mjs';
await beweis('Rückfrage nennt Änderungen, die es mit dem Pen nicht gibt', `
const text=id=>{oeffne(id);return bl()};
leer();pausiert(um(11,41));mahl("45","4",null,{pen:1});fertig();const spaet=neuest().id,davor=text(spaet);
const f=mahl("","2",um(12,1),{kor:1,pen:1});fertig();const danach=text(spaet);
const sagt=(f.match(/[^/]*Auch der Eintrag von 12:41[^/]*/)||[""])[0].trim(),NUR=/mit der Pumpe|aus der Pumpe|vom Pen|beim Pen/i;
pruefe("Korrektur 12:01 vom Pen nachgetragen, Pumpe steht seit 11:41","Was die Rückfrage über den Eintrag von 12:41 sagt, stimmt auch bei „Ja, mit Pen oder Spritze“, oder sie sagt dazu, dass es nur für die Pumpe gilt","Rückfrage: „"+sagt+"“ | Text im Eintrag 12:41 "+(davor===danach?"unverändert":"geändert"),!(sagt&&davor===danach&&!NUR.test(sagt)));
// andersherum: „fällt der Hinweis damit weg“, er bleibt aber stehen
leer();mahl("","2",um(9,1),{kor:1});fertig();const alt=neuest().id;pausiert(um(12,1));const h1=text(alt);const g=mahl("","4",um(10,31),{kor:1,pen:1});fertig();const h2=text(alt),weg=(g.match(/[^/]*Beim Eintrag von 09:01[^/]*/)||[""])[0].trim();
pruefe("Pod verstopft: 2 IE um 09:01 mit der Pumpe, Pause ab 12:01, dann 4 IE um 10:31 vom Pen nachgetragen","Der Hinweis im Eintrag 09:01 fällt weg, oder die Rückfrage sagt es nicht","Rückfrage: „"+weg+"“ | im Eintrag steht "+(/verstopft/.test(h2)?"der Hinweis immer noch":"kein Hinweis mehr"),/verstopft/.test(h1)&&!(weg&&/verstopft/.test(h2)&&!NUR.test(weg)));
`);
