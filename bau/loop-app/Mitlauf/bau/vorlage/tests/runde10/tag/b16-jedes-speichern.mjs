import { beweis } from './lauf.mjs';
await beweis('Speichern scheitert: Jede Art meldet „Nicht gespeichert“, nichts steht drin, „Nochmal speichern“ schreibt genau einmal', `
const bild=()=>JSON.stringify([W.eintraege,W.notizen,W.besonders,W.pumpenuhr,W.uhrAlt,W.werte,W.insulin]);
const probe=(n,vor,tun,da)=>{lage("fehler");vor();const alt=bild();tun();const f=S.frage?.titel,gleich=bild()===alt;pruefe(n+": erster Versuch","„Nicht gespeichert“, nichts geschrieben",(f||"„"+S.meldung+"“")+", "+(gleich?"unverändert":"geschrieben"),f==="Nicht gespeichert"&&gleich);
 k("raus");k("rein");pruefe(n+": App verlassen und zurück","Frage steht noch da",S.frage?.titel,S.frage?.titel==="Nicht gespeichert");
 k("nein");pruefe(n+": Zurück","nichts geschrieben",bild()===alt?"unverändert":"geschrieben",bild()===alt&&!S.frage);tun();k("ja");pruefe(n+": Nochmal speichern","einmal da",da(),da()===true&&!S.nochmal);};
probe("Fingertest",()=>{TU.fingertest();zeichne();tipp("115")},()=>k("fingerok"),()=>W.eintraege.filter(e=>e.typ==="Zucker"&&e.wert===115).length===1);
probe("Notiz",()=>{k("notiz");S.notiztext="Test";zeichne()},()=>k("notizok"),()=>W.notizen.filter(n=>n.text==="Test").length===1);
probe("Bewertung",()=>{k("tab","verlauf");k("oeffne",1)},()=>k("note","passend"),()=>eintrag(1).note==="passend");
probe("Besonderer Tag",()=>k("tab","verlauf"),()=>k("besonders","Heute"),()=>W.besonders[tagSchluessel(tagNr(JETZT)-0)]===true);
probe("Abbruch",()=>{k("tab","verlauf");k("oeffne",5);k("abbruch");k("zeit","abbruch");k("vor","+60");k("zeitok");tipp("4")},()=>k("abbruchok"),()=>eintrag(5).abbruch===true&&eintrag(5).du===4);
probe("Uhr an der Pumpe",()=>{k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","ja")},()=>k("zeitok"),()=>W.pumpenuhr.gleich===true&&S.meldung==="Notiert.");`);
