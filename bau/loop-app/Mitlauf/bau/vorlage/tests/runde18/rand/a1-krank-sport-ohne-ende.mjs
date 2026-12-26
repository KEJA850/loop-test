// Ohne Ende gilt „Krank“ bis heute, Sport und Alkohol nur für den Tag des Beginns. Und „Heute“ mit „Besonderer Tag?“ steht im Verlauf auch, wenn noch nichts eingetragen ist
import { beweis } from '../tag/gemein.mjs';
await beweis('Ohne Ende', `
const satz=()=>[...T.querySelectorAll(".arten ~ p.leise")].map(p=>p.innerText).filter(x=>/Vergleich/.test(x)).join(" ")||"keiner",EIN=/^Der Tag zählt/,VIELE=/^Diese Tage zählen/;
for(const [a,g,h,soll] of [["krank",0,0,VIELE],["krank",1,0,EIN],["krank",0,1,EIN],["krank",1,1,/^keiner$/],["sport",0,0,EIN],["sport",1,0,/^keiner$/],["sport",0,1,EIN],["alkohol",0,0,EIN],["alkohol",1,0,/^keiner$/]]){lage("normal");if(g||h){k("tab","verlauf");if(g)k("besonders","Gestern");if(h)k("besonders","Heute")}S=start();zeichne();k("notiz");k("notizart",a);k("zeit","eintrag");uhrStellen(um(20,1)-1440);k("zeitok");pruefe(ARTEN[a]+" seit gestern 20:01, ohne Ende, markiert: "+([g&&"gestern",h&&"heute"].filter(Boolean).join(" und ")||"nichts"),String(soll),satz(),soll.test(satz()))}
lage("leer");k("tab","verlauf");pruefe("Verlauf am allerersten Tag","Heute mit „Besonderer Tag?“ und „Noch nichts eingetragen.“",txt().slice(0,200),!!q("besonders","Heute")&&!q("besonders","Gestern")&&/Noch nichts eingetragen/.test(txt()));k("besonders","Heute");pruefe("angetippt","steht in der Datei",JSON.stringify(datenDatei().tage),datenDatei().tage.length===1);
`);
