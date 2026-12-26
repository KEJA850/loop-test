import { beweis } from './lauf.mjs';
await beweis('Daten: "Neu seitdem: nichts", obwohl sich die Datei geändert hat', `
const faelle={"Falsche Dosis 4,0 IE von 10:42 gelöscht":()=>{k("tab","verlauf");k("oeffne",1);k("loeschen");k("ja");},
"Korrekturfaktor auf 54 geändert":()=>{k("tab","einstellungen");k("werteblatt");k("wert","Korrekturfaktor");tipp("54");k("zeit","wert");k("zeitok");k("wertspeichern");k("ja");k("blattzurueck");},
"Insulin auf Fiasp geändert":()=>{k("tab","einstellungen");k("insulinblatt");k("insulin","Fiasp");k("zeitok");k("ja");},
"Heute als besonderer Tag markiert":()=>{k("tab","verlauf");k("besonders","Heute");}};
for(const [n,f] of Object.entries(faelle)){lage("normal");k("tab","daten");await senden();const alt=datei();f();k("tab","daten");const t=txt().match(/Neu seitdem (.*?) Bitte/)[1];pruefe(n+", Datei anders als die gesendete: "+(alt!==datei()),"Neu seitdem nennt eine Änderung",t,t!=="nichts");}`);
