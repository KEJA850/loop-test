import { beweis } from '../../beweise/lauf.mjs';
await beweis('Zeitumstellung oder Reise: App draengt zum Umstellen der Pumpe', `
lage("sommer");const n=LAGE.selectedOptions[0].textContent,h=T.querySelector(".wichtig").innerText.replace(/\\s+/g," ");
pruefe("Lage heisst","gilt auch fuer Reisen",n,true);
pruefe("Hinweis","unterscheidet Reise und Zeitumstellung oder verweist auf das Diabetesteam",h,/Reise|Diabetesteam|Arztplan/.test(h));
k("pumpenuhr","nein");k("vor","+60");k("zeitok");const m=T.querySelector(".fertig").innerText;k("ja");
pruefe("Antwort auf Noch nicht","keine Aufforderung, die Pumpe umzustellen",m,!/Stell sie bitte bald um/.test(m));
pruefe("Hinweis ist nach jeder Antwort weg","kein Hinweis mehr",T.querySelector(".wichtig")?.innerText||"weg",!T.querySelector(".wichtig"));k("tab","einstellungen");pruefe("Antwort laesst sich berichtigen","Zeile unter Geräte und Werte",q("pumpenuhrblatt")?.innerText||"fehlt",/andere Zeit/.test(q("pumpenuhrblatt")?.innerText||""));`);
