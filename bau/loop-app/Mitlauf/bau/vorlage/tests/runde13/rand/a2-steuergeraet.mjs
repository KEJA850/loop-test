// Ergänzungen vom Steuergerät: Uhr ab 3 Minuten, später umstellen ab 15 Minuten, 20 IE, Hilfe, Prozent von Anfang an. Alle Zahlen erfunden
import { beweis } from './lauf.mjs';
await beweis('Vom Steuergerät: Uhr, Bolusgrenze, Hilfe, Prozent', `globalThis.MIT_PROZENT=1;
const t=s=>(T.querySelector(s)?.innerText||"").replace(/\\s+/g," "),uhrZ=()=>datenDatei().pumpenuhr;
const AB3="Bis 2 Minuten Unterschied ist es dieselbe. Ab 3 Minuten tipp auf „Nein, eine andere“ und wähl danach hier in der App die Uhrzeit, die deine Pumpe zeigt, auf 5 Minuten genau. An der Pumpe verstellst du dafür nichts.";
lage("normal");k("tab","einstellungen");k("pumpenuhrblatt");pruefe("Blatt „Uhr an der Pumpe“","sagt, ab wann es eine andere ist",t(".blatt"),t(".blatt").includes(AB3));
k("pumpenuhr","nein");const schritte=[...T.querySelectorAll(".zeitwahl [data-tu=vor]")].map(b=>b.dataset.w).join(" ");k("vor","-5");pruefe("Uhr der Pumpe geht 5 Minuten vor","wählbar in 5er-Schritten, 12:46",schritte+" | "+t(".zeitwahl b"),/\\+5/.test(schritte)&&/-5/.test(schritte)&&/12:46/.test(t(".zeitwahl b"))&&!q("zeitok").disabled);
k("zeitok");k("zeitok");let d=uhrZ();pruefe("gespeichert","Abstand 65, Uhr der Pumpe jetzt 12:46",JSON.stringify(d)+" | "+uhrzeit(pumpenMin(JETZT)),d.at(-1).abstand===65+IPHPLUS&&uhrzeit(pumpenMin(JETZT))==="12:46");
pruefe("Einstellungen danach","andere Zeit",t(".inhalt").match(/Uhr an der Pumpe.{0,40}/)?.[0],/Uhr an der Pumpe.*andere Zeit/.test(t(".inhalt")));
k("pumpenuhrblatt");k("pumpenuhr","nein");pruefe("nochmal geöffnet","steht wieder auf 12:46",t(".zeitwahl b"),/12:46/.test(t(".zeitwahl b")));
W.werte.Basalrate=[[0,"0,50"],[765,"0,90"]];pruefe("Wechsel um 12:45 an der Pumpe, iPhone 12:41","es gilt schon die neue Rate",String(jetztWert("Basalrate")),jetztWert("Basalrate")===.9);
lage("leer");
for(const [m,soll] of [["-5",false],["+5",false],["+5 +5",false],["+5 +5 +5",true],["-60",true]]){lage("sommer");k("pumpenuhr","nein");let n=0;while(S.vor!==0&&n++<20)k("vor",S.vor>0?"-60":"+60");for(const x of m.split(" "))k("vor",x);k("zeitok");const f=S.frage?t(".frage"):"(kein Fenster)";pruefe("Hinweis beantwortet, Unterschied "+m,soll?"Fenster „Stellst du die Pumpe später um“":"kein Wort vom späteren Umstellen",f,/Stellst du die Pumpe später um/.test(f)===soll);if(S.frage)k("ja")}
// Maximaler Bolus
lage("normal");k("tab","einstellungen");k("werteblatt");const VIEL="Das ist viel für einen Bolus. Loop warnt ab 20 IE. Steht es so an deiner Pumpe, stimmt es.";
for(const [v,soll] of [["19,95",false],["20",true],["30",true]]){k("wert","Maximaler Bolus");tipp(v);k("zeit","wert");k("zeitok");pruefe("Maximaler Bolus "+v+" IE",soll?"Hinweis, Speichern geht":"kein Hinweis, Speichern geht",t(".warn")+" | gesperrt "+q("wertspeichern").disabled,(t(".warn")===VIEL)===soll&&!q("wertspeichern").disabled);k("blattzurueck");if(S.frage)k("ja")}
k("wert","Maximaler Bolus");tipp("31");pruefe("31 IE","gesperrt mit der Grenze",t(".aktion"),q("wertspeichern").disabled&&/0,05 bis 30/.test(t(".aktion")));k("blattzurueck");if(S.frage)k("ja");
// Hilfe
lage("normal");k("tab","einstellungen");pruefe("Hilfe","warum das Steuergerät andere Zahlen zeigt",t(".hinweis"),t(".hinweis").includes("Das Steuergerät zeigt andere Zahlen: Loop rechnet mit einer Kurve über 6 Stunden. Dein Steuergerät zieht gleichmäßig ab, bis die dort eingestellte Dauer um ist. Darum kann bei „Wirkt noch“ mehr oder weniger stehen als an der Pumpe, und auch Loops Vorschlag kann anders sein. Das ist kein Fehler."));
// Prozent
const an=()=>q("prozent")?.getAttribute("aria-checked");const pumpe=w=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",w)};
for(const w of ["Weniger","Mehr"]){lage("normal");pumpe(w);pruefe(w+" Basal, neuer Eintrag","„In Prozent eingestellt“ ist an, Tastatur ohne Komma",an()+" | "+t(".blatt").match(/(Weniger|Mehr) um/)?.[0]+" | Komma "+!!q("taste",","),an()==="true"&&!q("taste",","))}
k("prozent");k("pumpe","Weniger");pruefe("ausgeschaltet, dann „Weniger“ getippt","bleibt aus",an(),an()==="false");k("abbrechen");if(S.frage)k("ja");pumpe("Weniger");pruefe("nächster neuer Eintrag","wieder an",an(),an()==="true");
lage("normal");S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("pumpe","Mehr");pruefe("zuerst „Pausiert“, dann „Mehr“","an",an(),an()==="true");
W.eintraege=[];pumpe("Weniger");tipp("50");k("feld","dauer");tipp("2");k("fragen");const f=t(".frage");k("ja");const p=datenDatei().pumpe.at(-1);pruefe("50 % weniger für 2 h","Frage und Datei in Prozent",f+" | "+JSON.stringify(p),/50.% weniger/.test(f)&&p.prozent===50&&p.rate===null);
// 100 % weniger ist dasselbe wie 0 IE/h
lage("normal");W.eintraege=[];S=start();zeichne();k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("3");k("zeit","eintrag");k("vor","60");k("zeitok");k("fragen");k("ja");k("fertig");
for(const [ein,ie] of [["100",false],["0",true]]){pumpe("Weniger");if(ie)k("prozent");tipp(ein);k("feld","dauer");tipp("1");k("fragen");pruefe("kein Basal ("+(ie?"0 IE/h":"100 %")+"), ein verzögerter Bolus läuft","Hinweis „War die Pumpe pausiert“",t(".frage"),/War die Pumpe pausiert, ist auch dein verzögerter Bolus von 11:41 abgebrochen/.test(t(".frage")));k("nein")}
pumpe("Weniger");tipp("95");k("feld","dauer");tipp("1");k("fragen");pruefe("95 % weniger","ohne diesen Hinweis",t(".frage"),!/War die Pumpe pausiert/.test(t(".frage")));k("nein");
W.eintraege=[{id:60,typ:"Pumpe",art:"Weniger",rate:.4,zeit:660,eingabe:660,text:"0,40 IE/h",bis:800}];S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","+60");k("vor","+60");k("zeitok");pruefe("Frühere Pause vor einer Umstellung","Rat passt zum Schalter: um 100 %",t(".aktion"),/„Weniger Basal“ um 100.% \\(0.IE\\/h\\) mit Dauer/.test(t(".aktion")));
`);
