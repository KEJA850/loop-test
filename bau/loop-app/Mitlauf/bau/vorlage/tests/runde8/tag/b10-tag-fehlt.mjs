import { beweis } from './lauf.mjs';
await beweis('Rückfragen nennen bei Einträgen von gestern den Tag nicht', `
lage("normal");let f=glatt(basal("Weniger","0,4","1",1435));pruefe("Es ist 12:41. Weniger Basal ab gestern 12:46 nachgetragen",'„gestern, 12:46“ wie bei Pausiert',f,/gestern/.test(f));
lage("normal");const p=glatt(pause(600));pruefe("Gegenprobe Pausiert ab 02:41",'mit Zeit',p,true);
lage("normal");pause(1000);f=glatt(wieder(5));pruefe("Pause seit gestern 20:01, Läuft wieder um 12:36",'„gestern, 20:01 bis 12:36“',f,/gestern/.test(f));
lage("normal");k("tab","verlauf");k("oeffne",6);k("loeschen");f=S.frage.titel;pruefe("Dosis von gestern 12:15 löschen",'„von gestern, 12:15“',f,/gestern/i.test(f));`);
