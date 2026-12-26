// Eintragen und Wirklichkeit fallen auseinander. Je Fall: der richtige Weg bis in die Datei, und was sie liest, wenn sie falsch abbiegt. Die Tabelle dazu: grenzen.md
import { beweis } from './gemein.mjs';
await beweis('Alltag', `
globalThis.MIT_PROZENT=1;const neu=()=>{lage("normal");leer();S=start();zeichne()},datei=()=>datenDatei(),kurz=()=>JSON.stringify(datei().eintraege.filter(e=>!e.geloescht).map(e=>Object.fromEntries(Object.entries(e).filter(([a])=>["art","typ","zeit","kh","g","gramm","kohlenhydrate","dosis","ie","du","pen","insulin"].includes(a))))),gramm=()=>W.eintraege.reduce((s,e)=>s+(e.g||0),0),ie=()=>W.eintraege.reduce((s,e)=>s+(e.du||0),0),E=id=>{oeffne(id??neuest().id)},gut=(fall,weg,ok)=>pruefe(fall+": richtiger Weg","steht richtig drin",weg+" => "+gramm()+" g, "+ie()+" IE, "+W.eintraege.map(e=>e.typ+" "+uhr(abs(e))+(e.pen?" Pen":"")).join(", "),ok),falsch=(fall,t,re)=>pruefe(fall+": falsch abgebogen","die App sagt es",t.slice(0,600),re.test(t)),ja=w=>{k("ja",w);if(S.blatt==="vergleich")fertig()};
const ein=(g,d,t,o={})=>{S=start();zeichne();k("eintragen");if(o.kor)k("art","Korrektur");else tipp(g);k("feld","dosis");tipp(d);if(t!==JETZT)zeitSetzen(t);k("fragen");return fr()};      // bleibt vor dem „Ja“ stehen
// 1 vergessen einzutragen
neu();let f=ein("60","6",um(10,1));ja();gut("Vergessen einzutragen","Eintragen, Uhrzeit 10:01",abs(neuest())===um(10,1));
// 2 zu spät eingetragen, die Uhrzeit stand noch auf „Jetzt“
neu();f=ein("60","6",JETZT);falsch("Zu spät eingetragen, „Jetzt“ gelassen",f,/12:41 Uhr/);ja();E();k("aendern");k("zeit","eintrag");uhrStellen(um(10,1));k("zeitok");k("fragen");ja();gut("Zu spät eingetragen","Eintrag ändern, Uhrzeit",abs(neuest())===um(10,1)&&ie()===6);
// 3 falsche Art
neu();ein("60","6",um(12,1));ja();E();k("aendern");k("art","Korrektur");k("fragen");falsch("„Mahlzeit“ statt „Korrektur“",fr(),/60 g Essen werden aus dem Eintrag entfernt/);ja();gut("„Mahlzeit“ statt „Korrektur“","Eintrag ändern, Korrektur",gramm()===0&&ie()===6);
neu();ein("","6",um(12,1),{kor:1});ja();E();k("aendern");falsch("„Korrektur“ statt „Mahlzeit“",bl(),/Gehört Essen dazu\\? Dann lösch den Eintrag und trag ihn als „Mahlzeit“ neu ein/);k("abbrechen");E();k("loeschen");ja();ein("60","6",um(12,1));ja();gut("„Korrektur“ statt „Mahlzeit“","löschen, neu als Mahlzeit",gramm()===60&&ie()===6);
neu();k("eintragen");k("art","Nur Essen");tipp("60");zeitSetzen(um(12,1));k("fragen");E();k("aendern");falsch("„Nur Essen“, Insulin fehlt",bl(),/Trag es extra als „Korrektur“ ein/);k("abbrechen");ein("","6",JETZT,{kor:1});ja();gut("„Nur Essen“, Insulin fehlt","Korrektur dazu",gramm()===60&&ie()===6);
neu();weniger("30","2",um(12,1));E();falsch("„Weniger“ statt „Mehr“",bl(),/Vertippt\\? Lösch den Eintrag und trag ihn neu ein/);
// 4 zwei Dinge in einem
neu();k("eintragen");tipp("60");falsch("Essen und Korrektur zusammen",bl(),/ganze Dosis, auch mit Korrektur/);k("abbrechen");k("ja");ein("60","8",JETZT);ja();gut("Essen und Korrektur zusammen","eine Mahlzeit mit der ganzen Dosis",gramm()===60&&ie()===8);
neu();k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("art","Pumpe");k("pumpe","Pausiert");k("fragen");ja();falsch("Dosis getippt, dann im selben Blatt die Pumpe",S.meldung+" "+bl(),/noch nicht eingetragen/);
// Pod fällt von selbst aus: Frage und Antwort passen auch dann
for(const [p,frage,ja] of [["Pausiert","Hat deine Pumpe die Insulinabgabe gestoppt?","Ja, gestoppt"],["Weniger","Hast du das an deiner Pumpe schon umgestellt?","Ja, umgestellt"]]){neu();k("eintragen");k("art","Pumpe");k("pumpe",p);if(p==="Weniger"){tipp("30");k("feld","dauer");tipp("1")}k("fragen");pruefe(p+": Frage und Knopf",frage+" / "+ja,S.frage.titel+" / "+S.frage.ja,S.frage.titel===frage&&S.frage.ja===ja)}
// 5 Teil nicht gegessen
neu();ein("60","6",um(12,1));ja();E();k("aendern");k("feld","kh");tipp("40");k("fragen");falsch("Weniger gegessen",fr(),/40 g/);ja();gut("Weniger gegessen","Eintrag ändern, Gramm",gramm()===40&&ie()===6);
neu();ein("60","6",um(12,1));ja();E();k("loeschen");falsch("Gar nichts gegessen, will löschen",fr(),/Insulin abgegeben, aber nicht gegessen\\? Dann „Eintrag ändern“ und „Korrektur“/);
// 6 nachgespritzt
for(const v of [20,90,170]){neu();ein("60","6",JETZT-v);ja();f=ein("60","2",JETZT);falsch("Nachgespritzt nach "+v+" Minuten, Essen nochmal getippt",f,/60 g mit 6,0 IE eingetragen\\. War es dasselbe Essen\\?.*Kam nur Insulin dazu, geh zurück und tipp oben auf „Korrektur“/);k("nein");k("art","Korrektur");k("fragen");const g=fr();pruefe("dann auf „Korrektur“ getippt","2 IE stehen noch da, sagt dass die Gramm nicht gespeichert werden",g,/2,0 IE/.test(g)&&/Die getippten 60 g werden nicht gespeichert/.test(g));ja();gut("Nachgespritzt nach "+v+" Minuten","zurück, Korrektur",gramm()===60&&ie()===8)}
neu();ein("60","6",um(10,1));ja();k("eintragen");k("feld","dosis");tipp("2");falsch("Nachgespritzt, nur die Dosis getippt",bl(),/Noch offen: Kohlenhydrate\\. Nur Insulin\\? Dann oben „Korrektur“/);
neu();k("eintragen");k("art","Nur Essen");tipp("60");zeitSetzen(um(11,1));k("fragen");f=ein("60","6",JETZT);falsch("Zuerst ohne Insulin gegessen, später doch gespritzt",f,/Um 11:01 hast du schon 60 g ohne Insulin eingetragen\\. War es dasselbe Essen\\?/);
// 7 Pen und Pumpe
neu();ein("60","4",JETZT);ja();f=ein("","2",JETZT,{kor:1});falsch("Teil aus der Pumpe, Teil mit dem Pen",f,/Um 12:41 sind schon 4,0 IE eingetragen/);ja("pen");gut("Teil aus der Pumpe, Teil mit dem Pen","Mahlzeit mit der Pumpe, Korrektur mit dem Pen",gramm()===60&&ie()===6&&W.eintraege.filter(e=>e.pen).length===1);
neu();ein("","2",um(12,1),{kor:1});ja();E();k("loeschen");falsch("Pumpe statt Pen angetippt",fr(),/oder du es gleich richtig neu einträgst/);
neu();ein("60","6",um(12,1));ja();E();k("loeschen");falsch("Pumpe statt Pen angetippt, bei einer Mahlzeit",fr(),/doppelt drinsteht oder nicht stimmt/);
// 8 jemand anderes, und der Platz zum Nachlesen
S=start({ansicht:"einstellungen"});zeichne();k("tipps");const t=bl();pruefe("Zum Nachlesen unter „Damit nichts fehlt“","alle sechs Fälle",t.slice(t.indexOf("Wenn etwas anders"),t.indexOf("Vorher bei Kevin")),["Vergessen einzutragen","Weniger gegessen","Später noch Insulin dazu abgegeben","Pumpe und Pen benutzt","Pumpe und Pen verwechselt","Jemand anderes hat dir Insulin gegeben"].every(x=>t.includes(x)));
`);
