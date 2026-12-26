import { beweis } from './lauf.mjs';
await beweis('Mahlzeit doppelt eingetragen: Der Rat in der Löschfrage lässt das Essen zweimal stehen', `
lage("normal");mahl("45","4");k("fertig");mahl("45","4");k("fertig");const id=W.eintraege[0].id;k("oeffne",id);k("loeschen");const f=S.frage.titel+" "+glatt(S.frage.text);
const rat=/Hast du gegessen, tipp auf „Eintrag ändern“ und dann auf „Nur Essen“\\./.test(f);
if(rat){k("nein");k("aendern");k("art","Nur Essen");k("fragen");k("ja")}else k("ja");
const g=datenDatei().eintraege.filter(e=>+e.id>10&&!e.geloescht).reduce((s,e)=>s+e.gramm,0);
pruefe("45 g einmal gegessen, zweimal eingetragen. Frage beim Löschen: "+f+(rat?" Sie hat gegessen und folgt dem Rat.":""),"45 g in der Datei",g+" g in der Datei",g===45);`);
