import { beweis } from './lauf.mjs';
await beweis('Zucker ist TIEF oder fällt schnell, sie öffnet einen schon eingetragenen Bolus: "keinen laufenden Bolus abbrechen" steht wieder da', `
const lies1=()=>(blattText().match(/Ändere wegen.*?Arztplan\\./)||["(kein Satz)"])[0],schlecht=t=>/keinen laufenden Bolus abbrechen/.test(t);
for(const [l,n] of [["tief","Sensor zeigt TIEF"],["sinkt","Zucker 4,4, sinkt schnell"]]){lage(l);k("oeffne",1);const t=lies1();pruefe(n+", auf Heute 'Mahlzeit, 45 g, Jetzt bewerten' antippen","kein Satz, der das Abbrechen verbietet (Umbauplan T17)",t,!schlecht(t));}
// Bolus vor 2 Minuten eingetragen, da war alles normal. Dann faellt der Zucker, sie schaut nochmal in den Eintrag
lage("normal");dosis("45","4");k("fragen");k("ja");await w(500);k("fertig");const id=W.eintraege[0].id;W.lage="tief";zeichne();const z=T.querySelector(".zucker").innerText.replace(/\\s+/g," ");k("oeffne",id);const t=lies1();pruefe("Gerade eingetragen (Loop 3,4 IE), jetzt zeigt Heute '"+z+"', Eintrag nochmal geöffnet","kein Satz, der das Abbrechen verbietet",t,!schlecht(t));
lage("tief");dosis("45","4");k("fragen");k("ja");await w(500);const g=lies1();pruefe("Gegenprobe: neue Dosis bei TIEF (Runde 6, ablauf-1)","kein Satz, der das Abbrechen verbietet",g,!schlecht(g));`);
