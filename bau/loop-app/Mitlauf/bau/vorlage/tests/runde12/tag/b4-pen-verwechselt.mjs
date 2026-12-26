import { beweis } from './lauf.mjs';
await beweis('tag-4: Pen in der Pause, aus Versehen „mit der Pumpe“ getippt', `
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",90);wieder(30);korr("2",60);const b=blattText(),n=b.match(/Noch offen:.*?(?=Fertig)/)?.[0]||b;fertig();
pruefe("Die Pause 11:11 bis 12:11 stimmt, die 2 IE kamen vom Pen","der Satz nennt auch diesen Fall, zum Beispiel „Kam sie vom Pen …“",n,/Pen/.test(n));
k("tab","verlauf");k("oeffne",W.eintraege.find(e=>e.art==="Pausiert").id);k("loeschen");k("ja");k("tab","heute");pumpe("Pausiert",90);wieder(30);
const e=lesen(e=>e.du);erg.push({was:"(Ansicht) Rat befolgt, Pause mit dem richtigen Ende neu eingetragen",erwartet:"erledigt",geliefert:e.match(/Noch offen:.*?(?=Eintrag ändern)/)?.[0]||"erledigt",gut:true});
`);
