import { beweis } from './lauf.mjs';
await beweis('Vergessenes „Weniger“, das eine schon notierte Pause beendet hat: Die wahre Zeit lässt sich nicht eintragen, und die Meldung sagt nicht, wie es geht', `
const versuch=h=>{const r=basal("Weniger","0,4",h,120);if(/^GESPERRT/.test(r)){k("abbrechen");k("ja");return r.replace(/ In der App notieren/,"")}const p=datenDatei().pumpe.find(x=>x.art==="weniger"&&+x.id>10);const t="geht, in der Datei 10:41 bis "+p.ende.slice(11,16);return t};
const neu=()=>{lage("normal");pause(75);wieder(60)};
neu();const a=versuch("2");neu();const b=versuch("1");neu();const c=versuch("0,5");
const gut=/bis 11:26/.test(a+b+c)||/lösch/i.test(a);
pruefe("Pause 11:26 bis 11:41 ist notiert. Vorher lief Weniger ab 10:41 (geplant 2 h), das hat sie vergessen","Weniger 10:41 bis 11:26, oder die Meldung sagt: zuerst die Pause löschen, dann beides der Reihe nach","2 h: "+a+" | 1 h: "+b+" | 0,5 h: "+c+" | 0,75 h: "+(neu(),versuch("0,75")),gut);`);
