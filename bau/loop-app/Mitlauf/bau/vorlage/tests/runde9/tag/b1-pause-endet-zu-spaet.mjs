import { beweis } from './lauf.mjs';
await beweis('Pause vergessen zu beenden, dann „Weniger“: Die Pause wird still bis jetzt verlängert', `

// Pause um 09:41, um 10:11 lief die Pumpe wieder (nicht notiert), um 12:41 stellt sie „Weniger“ ein. An der DASH geht das nur, wenn sie wieder läuft
lage("normal");pause(180);const f=glatt(basal("Weniger","0,4","1",0));
pruefe("Rückfrage zu „Weniger“ bei notierter Pause","fragt nach „Läuft wieder“, so wie bei einer Dosis",f,/Läuft wieder/.test(f));
const p=datenDatei().pumpe.find(x=>x.art==="pausiert");
const g=glatt((lage("normal"),pause(180),pause(0)));
pruefe("Rückfrage zur zweiten Pause bei noch notierter erster","fragt nach „Läuft wieder“",g,/Läuft wieder/.test(g));
`);
