import { beweis } from './lauf.mjs';
await beweis('tag-1: Insulin abgegeben, dann doch nicht gegessen', `
lage("normal");W.eintraege=[];zeichne();mahl(45,"4",120);fertig();const id=W.eintraege[0].id,vorher=WIRKT().insulin;
k("tab","verlauf");k("oeffne",id);k("aendern");k("feld","kh");tipp("0");
const nullG=q("fragen").disabled,sperre=T.querySelector(".aktion").innerText.replace(/\\s+/g," "),korrektur=!q("art","Korrektur").disabled;
pruefe("Eintrag ändern: Essen lässt sich herausnehmen, das Insulin bleibt","0 g geht oder „Korrektur“ ist wählbar","0 g: "+(nullG?"gesperrt ("+sperre+")":"geht")+", Korrektur: "+(korrektur?"wählbar":"grau"),!nullG||korrektur);
if(korrektur){k("art","Korrektur");k("fragen");const f=frageText();pruefe("Die Frage nennt, was wegfällt","45 g",f,/45 g/.test(f)&&/4,0 IE/.test(f));k("ja");const d=datenDatei().eintraege.find(e=>e.id===String(id));pruefe("Datei danach","4 IE, keine Gramm, Art korrektur",d.dosis+" IE, "+d.gramm+" g, "+d.art,d.dosis===4&&d.gramm===null&&d.art==="korrektur");raus()}
function raus(){while(S.blatt||S.frage)k(S.frage?"nein":q("abbrechen")?"abbrechen":"fertig")}
lage("normal");W.eintraege=[];zeichne();mahl(45,"4",120);fertig();k("tab","verlauf");
k("oeffne",W.eintraege[0].id);k("loeschen");const l=frageText();
pruefe("Löschfrage nennt den Weg, wenn nur das Essen ausfiel","Hinweis, dass das Insulin sonst auch weg ist, und wie es drinbleibt",l,/nicht gegessen|Essen fiel aus|Essen ausgefallen/i.test(l)&&/Korrektur/.test(l));
k("ja");k("tab","heute");const d2=datenDatei().eintraege.filter(e=>!e.geloescht&&e.dosis);
erg.push({was:"(nur zur Ansicht) Wirkt noch vor und nach dem Löschen, Dosen in der Datei",erwartet:"4 IE sind wirklich im Körper",geliefert:z(vorher)+" IE, danach "+z(WIRKT().insulin)+" IE, Dosen: "+d2.length,gut:true});
`);
