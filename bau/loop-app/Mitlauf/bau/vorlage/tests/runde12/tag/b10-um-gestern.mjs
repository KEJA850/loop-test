import { beweis } from './lauf.mjs';
await beweis('tag-10: „Um gestern, 22:11“ statt „Gestern um 22:11“', `
lage("normal");W.eintraege=[];zeichne();const texte=[];const S0=(n,t)=>{for(const m of t.matchAll(/[Uu]m (vor)?gestern, \\d\\d:\\d\\d/g))texte.push(n+": "+m[0])};
mahl(45,"6",900,{verz:["3","2"]});fertig();S0("Frage Pause",pumpe("Pausiert",870));const id=W.eintraege.find(e=>e.du).id;S0("Eintrag offen",lesen(e=>e.du));
k("abbruch");tipp("4");k("abbruchok");S0("Verlauf nach dem Abbruch",txt());k("tab","heute");wieder(780);S0("Frage zweiter Bolus",mahl(30,"2",885,{verz:["1","1"]}));S0("Danach",blattText());fertig();S0("Frage Dosis in der Pause",korr("1",840));S0("Danach",blattText());fertig();
pruefe("Alle Sätze mit einer Zeit von gestern","keiner beginnt mit „um gestern, “",[...new Set(texte)].join(" | ")||"keiner",!texte.length);
`);
