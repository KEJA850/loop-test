// Gegenproben zu den Loesungen: node gegen.mjs <vorlage.html>
import { beweis } from './lauf.mjs';
await beweis('Gegenproben', `
lage("normal");verz("50","6","3","2",60);k("fertig");let id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("4,5");k("zeit","abbruch");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");k("abbruchok");
verz("30","4","2","1",30);let b=blattText();k("fertig");
pruefe("tag-4: Abbruch 12:11 richtig, zweiter Bolus 12:11","kein Noch offen",b.slice(-200)+" | "+(offenerAbbruch(eintrag(id))?"offen":"nicht offen"),/nichts mehr zu tun/.test(b)&&!offenerAbbruch(eintrag(id)));
lage("normal");verz("50","6","3","2",60);k("fertig");id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("4,5");k("abbruchok");verz("30","4","2","1",30);k("fertig");k("oeffne",id);k("abbruch");k("zeit","abbruch");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");k("abbruchok");
pruefe("tag-4: danach Abbruch auf 12:11 berichtigt","Hinweis weg",(offenerAbbruch(eintrag(id))?"noch da":"weg")+" std "+eintrag(id).std,!offenerAbbruch(eintrag(id)));
lage("normal");verz("50","6","3","1",60);k("fertig");id=W.eintraege[0].id;k("oeffne",id);k("abbruch");tipp("5");k("zeit","abbruch");for(let i=0;i<4;i++)k("vor","+5");k("zeitok");k("abbruchok");k("oeffne",id);k("aendern");k("zeit","eintrag");for(let i=0;i<4;i++)k("vor","+5");k("zeitok");k("fragen");let f=glatt(S.frage.text);k("ja");
pruefe("datenweg-8: Beginn 20 Min. frueher, Abbruch genau am geplanten Ende","kein Hinweis",f+" std "+eintrag(id).std,!/Stimmen die Zeiten/.test(f));
lage("normal");k("eintragen");k("art","Nur Essen");tipp("45");k("fragen");if(S.frage)k("ja");k("eintragen");k("art","Mahlzeit");tipp("45");k("feld","dosis");tipp("4");k("fragen");f=glatt(S.frage.text);k("ja");k("fertig");
pruefe("tag-1: davor nur Essen ohne Insulin","zuerst das nächste, dazu das zweite mit gleich vielen Gramm",f,/^.*Um 12:41 hast du schon 45.g ohne Insulin eingetragen und um 10:42 45.g mit 4,0.IE\. War es eines davon\?.*Kam nur Insulin dazu, geh zurück und tipp oben auf „Korrektur“/.test(f));
W.werte.Basalrate=[[0,"0,60"],[360,"1,20"]];W.werte["Maximale Basalrate"]=[[0,"2,00"]];const h=(vor,std)=>warnung({art:"Pumpe",pumpe:"Mehr",prozent:true,rate:"95",dauer:std,vor});
pruefe("regeln-2: 04:41 fuer 1 h (endet 05:41)","kein Hinweis",h(480,"1")||"keiner",!h(480,"1"));
pruefe("regeln-2: 05:01 fuer 1 h (endet 06:01)","Hinweis",h(460,"1"),!!h(460,"1"));
pruefe("regeln-2: 05:00 fuer 1 h (endet genau 06:00)","kein Hinweis",h(461,"1")||"keiner",!h(461,"1"));
pruefe("regeln-2: ueber Mitternacht, 23:41 gestern fuer 7 h","Hinweis",h(780,"7"),!!h(780,"7"));
pruefe("regeln-2: Dauer noch leer","kein Absturz",h(480,"")||"keiner",true);`);
