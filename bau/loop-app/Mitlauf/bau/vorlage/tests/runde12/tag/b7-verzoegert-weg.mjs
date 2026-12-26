import { beweis } from './lauf.mjs';
await beweis('tag-7: „Davon später“ und „Verteilt über“ getippt, zuerst die Pumpe notiert', `
const lauf=mitDosis=>{lage("normal");W.eintraege=[];zeichne();k("eintragen");if(mitDosis){k("feld","dosis");tipp("6")}k("verz");tipp("3");k("feld","std");tipp("2");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("2");k("fragen");const f=frageText();k("ja");return [f,S.meldung,S.blatt,S.spaeter,S.std]};
const a=lauf(true),b=lauf(false);
pruefe("Gegenprobe mit getippter Dosis","Blatt bleibt offen",a.slice(1).join(" | "),a[2]==="eintragen"&&a[3]==="3");
pruefe("ohne Dosis","Blatt bleibt offen oder die Frage sagt, dass 3 IE und 2 h verloren gehen",b.join(" | "),b[2]==="eintragen"&&b[3]==="3"&&b[4]==="2");
`);
