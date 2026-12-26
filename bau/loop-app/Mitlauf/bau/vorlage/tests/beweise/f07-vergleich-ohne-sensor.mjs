import { beweis } from './lauf.mjs';
await beweis('Vergleich mit Loop, obwohl Loop gar nichts vorschlagen kann', `
for(const [l,n] of [["keinsensor","Noch kein Sensor"],["leer","Erster Tag, noch keine Einträge"]]){lage(l);const oben=txt();dosis("45","4");k("fragen");k("ja");
pruefe("Situation "+n,"kein Vergleich, nur Grund","Heute zeigt: "+(/Noch kein Sensor verbunden/.test(oben)?"Noch kein Sensor verbunden":"Noch keine Einträge")+". Danach: "+(T.querySelector(".satz")?.innerText),W.eintraege[0].loop==null)}
lage("normal");document.querySelector('#sprung [data-i="0"]').click();k("schritt");k("insulin","NovoRapid");k("schritt");
for(const [n,v] of Object.entries({"Basalrate":["0,8"],"Kohlenhydrate zu Insulin":["10"],"Korrekturfaktor":["45"],"Korrekturbereich":["100","110"],"Sicherheitsgrenze":["80"],"Maximaler Bolus":["10"],"Maximale Basalrate":["3"]})){k("wert",n);v.forEach((x,i)=>{k("feld",String(i));tipp(x)});k("wertspeichern")}
k("pumpenuhrblatt");k("pumpenuhr","ja");k("schritt");k("schritt");await w(1700);const fertig=/Fertig eingerichtet/.test(txt());dosis("45","4");k("fragen");k("ja");
pruefe("Ganze Einrichtung durchgeklickt (fertig: "+fertig+"), gleich danach die erste Dosis","Noch kein Vergleich ... Ab morgen",T.querySelector(".satz")?.innerText,W.eintraege[0].loop==null);`);
