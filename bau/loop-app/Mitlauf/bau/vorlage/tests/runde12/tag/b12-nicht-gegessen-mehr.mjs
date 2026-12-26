import { beweis } from './lauf.mjs';
await beweis('tag-1: Essen herausnehmen, auch mit Bewertung, verzögert, abgebrochen und über „Nur Essen“', `
const zuKorr=()=>{const e=W.eintraege.find(e=>e.typ==="Mahlzeit"&&e.id>10);k("tab","verlauf");k("oeffne",e.id);k("aendern");k("art","Korrektur");const tasten=!!q("taste","1");k("fragen");const f=frageText();k("ja");k("tab","heute");const d=datenDatei().eintraege.find(x=>x.id===String(e.id));return {tasten,f,d:{art:d.art,gramm:d.gramm,essen:d.essen_zeit,tempo:d.tempo,dosis:d.dosis,verz:d.verzoegert,loop:!!d.loop,grund:d.ohne_vergleich,bew:d.bewertungen.map(b=>b.note),frueher:d.frueher.map(x=>x.stand.art+" "+x.stand.gramm)}}};
const neu=()=>{lage("normal");W.eintraege=[];zeichne()};
neu();mahl(45,"4");k("note","passend");fertig();const mitNote=zuKorr();
neu();mahl(45,"6",60,{verz:["3","2"]});fertig();const verz=zuKorr();
neu();mahl(45,"6",60,{verz:["3","2"]});fertig();{const e=W.eintraege[0];k("tab","verlauf");k("oeffne",e.id);k("abbruch");tipp("4");k("abbruchok");k("tab","heute")}const abbruch=zuKorr();
neu();mahl(45,"4",60);fertig();{const e=W.eintraege[0];k("tab","verlauf");k("oeffne",e.id);k("aendern");k("art","Nur Essen");k("art","Korrektur");k("fragen")}const hin=frageText();k("ja");
const gut=x=>x.d.art==="korrektur"&&x.d.gramm===null&&x.d.essen===null&&x.d.tempo===null&&x.d.dosis>0&&!x.d.loop&&x.d.frueher.at(-1)==="mahlzeit 45"&&/45 g Essen werden aus dem Eintrag entfernt/.test(x.f);
for(const [n,x] of Object.entries({"mit Bewertung":mitNote,"verzögert":verz,"abgebrochen":abbruch}))pruefe(n,"Korrektur ohne Gramm, alter Stand in frueher, Frage nennt das Essen",x.f+" | "+JSON.stringify(x.d),gut(x));
pruefe("mit Bewertung: Note fällt mit dem Vergleich weg","letzte Note leer",JSON.stringify(mitNote.d.bew),mitNote.d.bew.at(-1)===null);
pruefe("über „Nur Essen“ zu „Korrektur“","nur das Essen fällt weg",hin,/45 g Essen werden/.test(hin)&&!/IE werden aus dem Eintrag/.test(hin));`);
