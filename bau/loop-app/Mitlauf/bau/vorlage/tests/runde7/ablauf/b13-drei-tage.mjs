import { beweis } from './lauf.mjs';
await beweis('"Gilt seit", "Gewechselt um" und "Umgestellt um" hören nach 3 Tagen auf, ohne es zu sagen', `
const zurueck=()=>{for(let i=0;i<130;i++)k("vor","+60");return zeitVon(JETZT-S.vor)};
const tag5=/19\\. Dezember/, sagt=t=>/höchstens|Bis zu|weiter zurück/.test(t);
const falle={"Neuer Korrekturfaktor, gilt seit":()=>{k("tab","einstellungen");k("werteblatt");k("wert","Korrekturfaktor");tipp("3");k("zeit","wert")},"Insulin gewechselt um":()=>{k("tab","einstellungen");k("insulinblatt");k("insulin","Fiasp")},"Uhr an der Pumpe umgestellt um":()=>{k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","ja")}};
for(const [n,f] of Object.entries(falle)){lage("normal");f();const z=zurueck(),t=blattText();pruefe(n+", war vor 4 Tagen (Testbeginn 19.12.), 130-mal −1 h","geht bis Testbeginn, oder das Blatt nennt die Grenze","bleibt bei '"+z+"' stehen, Text im Blatt: "+t.slice(0,140),tag5.test(z)||sagt(t));}`);
