import { beweis } from './lauf.mjs';
await beweis('tag-8: Vergessene Umstellung nachtragen, die Pause davor ist schon abgelöst', `
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",220);pumpe("Weniger",100,"0,4","1");const f=pumpe("Mehr",160,"1,4","0,5");
const rat=/zuerst auf „Läuft wieder“ tippen/.test(f),heute=!!q("laeuft");const e=lesen(e=>e.art==="Pausiert"),imEintrag=/Läuft wieder|Vorzeitig beendet/.test(e);
pruefe("Pause 09:01, Weniger 11:01 bis 12:01, dann Mehr ab 10:01","ein Rat, den man befolgen kann","Frage: "+f.match(/Damit endet.*?zu lang\\./)?.[0]+" || Knopf auf Heute: "+(heute?"ja":"nein")+", im Eintrag: "+(imEintrag?"ja":"nein"),!rat||heute||imEintrag);
`);
