import { beweis } from '../../beweise/lauf.mjs';
await beweis('Vertippter Fingertest geloescht, Vergleich mit Loop bleibt', `
lage("alt");k("fingertest");tipp("14");k("fingerok");
dosis("45","4");k("fragen");k("ja");const e=W.eintraege[0];
pruefe("Vergleich gibt es nur dank Fingertest","Zahl von Loop","Loop "+e.loop,e.loop!=null);
k("note","passend");k("fertig");
const f=W.eintraege.find(x=>x.typ==="Zucker");k("tab","verlauf");k("oeffne",f.id);k("loeschen");const fr=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");
pruefe("Zuckerwert ist weg","weg",W.eintraege.filter(x=>x.typ==="Zucker").length,!W.eintraege.some(x=>x.typ==="Zucker"));
pruefe("Vergleich danach, oder Warnung beim Loeschen","kein Vergleich mehr, weil der einzige Zuckerwert weg ist","Loop "+e.loop+", Bewertung "+e.note+", Frage: "+fr,e.loop==null||/Vergleich/.test(fr));
k("tab","daten");pruefe("Datenseite zaehlt die Bewertung mit","nicht mitgezaehlt",(T.innerText.replace(/\\s+/g," ").match(/Bewertungen \\d+ von \\d+/)||[])[0],W.eintraege.filter(x=>x.note).length===3);`);
