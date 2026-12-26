import { beweis } from './lauf.mjs';
await beweis('Mahlzeit eingetragen, Insulin kam nicht an: Der Rat zum Löschen nimmt auch das Essen weg', `
lage("normal");dosis("45","4");k("fragen");k("ja");await w(500);k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("loeschen");const f=S.frage.titel+" "+S.frage.text;k("ja");const g=datenDatei().eintraege.filter(e=>e.zeit.includes("T12:41")&&!e.geloescht).reduce((a,e)=>a+(e.gramm||0),0);
pruefe("45 g gegessen, 4 IE kamen nicht an (Pod-Fehler). Sie folgt der Frage: "+f,"Die 45 g bleiben, oder die Frage sagt, dass auch das Essen verschwindet",g+" g übrig, Essen "+(/g\\b|Essen|gegessen/.test(f)?"":"nicht ")+"erwähnt",g===45||/45|Essen|gegessen/.test(f));
for(const [l,eid,was] of [["tief",1,"Sensor TIEF, Mahlzeit von 10:42 ändern, Dosis leeren"],["normal",6,"Mahlzeit von gestern 12:15 ändern, Dosis leeren"]]){lage(l);k("tab","verlauf");k("oeffne",eid);k("aendern");k("feld","dosis");while(S.dosis)k("taste","weg");const n=q("art","Nur Essen"),t=(blattText().match(/Noch offen:.*?(?= Änderung)/)||[""])[0];
pruefe(was,"Weg zu 'Nur Essen' ist frei",t+" Der Knopf 'Nur Essen' ist "+(n.disabled?"grau":"frei"),!n.disabled);}`);
