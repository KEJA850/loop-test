import { beweis } from './lauf.mjs';
await beweis('Pumpenuhr: Ein falsches "Ja, umgestellt" lässt sich nicht mehr berichtigen, und niemand fragt, seit wann', `
lage("sommer");const vorher=W.eintraege.length;k("pumpenuhr","ja");
pruefe("Nach einem Tipp auf Ja","Rückfrage oder Frage: Seit wann?",S.frage?.titel||(S.blatt==="zeit"?"Zeitwahl":"nichts, nur: "+S.meldung),!!S.frage||S.blatt==="zeit");
if(S.frage)k("ja");if(S.blatt==="zeit"){k("zeitok");if(S.frage)k("ja")}
const re=/pumpenuhr|uhr an (deiner|der) pumpe|zeitzone/i,wo=[];W.lage="normal";
for(const a of ["heute","verlauf","daten","einstellungen"]){S=start({ansicht:a});zeichne();if(re.test(txt()))wo.push(a)}
for(const b of ["meldungen"]){S=start({blatt:b,zurueck:null});zeichne();if(re.test(txt()))wo.push(b)}
pruefe("Wo man die Antwort später sieht oder ändert","zum Beispiel im Verlauf oder unter Geräte und Werte",wo.join(", ")||"nirgends, Einträge vorher "+vorher+", nachher "+W.eintraege.length,wo.length>0);`);
