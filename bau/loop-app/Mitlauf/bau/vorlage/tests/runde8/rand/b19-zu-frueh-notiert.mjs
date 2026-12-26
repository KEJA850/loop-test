import { beweis } from './lauf.mjs'; import { writeFileSync } from 'node:fs';
await beweis('„Gilt seit“ zu früh gewählt und berichtigt: Die App sagt „Wert gespeichert.“, in der Datei gilt weiter die falsche Zeit', `
const gilt=(d,name,m)=>{const l=(d.werte||[]).filter(w=>w.name===name&&w.ab<=iso(m));return l.at(-1).zeilen[0][1]};   // Regel aus DATENFORMAT.md: zuletzt eingetragen, zu dieser Zeit schon gültig
const wechsel=(n,zahl,tage)=>{k("tab","einstellungen");k("werteblatt");k("wert",n);if(zahl){tipp(zahl)}k("zeit","wert");while(S.vor)k("vor","-1440");for(let i=0;i<tage;i++)k("vor","+1440");k("zeitok");k("wertspeichern");const f=blattText();k("ja");return f};
lage("normal");wechsel("Kohlenhydrate zu Insulin","8",3);const eins=gilt(datenDatei(),"Kohlenhydrate zu Insulin",JETZT-2*1440);k("blattzurueck");
const frage=wechsel("Kohlenhydrate zu Insulin","",0);const zwei=gilt(datenDatei(),"Kohlenhydrate zu Insulin",JETZT-2*1440);
sag("Zuerst: 8 g, gilt seit vor 3 Tagen (falsch getippt), vor 2 Tagen gilt:",eins);sag("Berichtigung:",frage);sag("Datei:",datenDatei().werte.filter(w=>w.name==="Kohlenhydrate zu Insulin").map(w=>w.zeilen[0][1]+" g ab "+w.ab.slice(5,16)).join(" | "));
pruefe("Berichtigt auf „Gilt seit: Jetzt“. Was galt vor 2 Tagen?","wieder 10 g, der alte Wert",zwei+" g",zwei===10);`);
