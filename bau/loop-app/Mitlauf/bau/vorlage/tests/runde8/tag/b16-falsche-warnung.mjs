import { beweis } from './lauf.mjs';
await beweis('Pumpenänderung von letzter Nacht nachgetragen: Die Warnung vergleicht mit der Basalrate von jetzt', `
const warn=(a,r,m)=>{k("eintragen");k("art","Pumpe");k("pumpe",a);tipp(r);k("feld","dauer");tipp("1");vor(m);const t=T.querySelector(".blatt .warn")?.innerText||"keine Warnung";k("abbrechen");k("ja");return t};
lage("normal");let t=warn("Mehr","0,9",700);pruefe("Plan: ab 00:00 0,80, ab 06:00 0,95. Mehr mit 0,90 ab 01:01 bis 02:01","keine Warnung, 0,90 ist mehr als 0,80",t,t==="keine Warnung");
t=warn("Weniger","0,85",700);pruefe("Weniger mit 0,85 ab 01:01 bis 02:01","Warnung, 0,85 ist nicht weniger als 0,80",t,t!=="keine Warnung");`);
