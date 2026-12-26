import { beweis } from './lauf.mjs';
await beweis('Einrichtung unterbrochen: Beim nächsten Öffnen ist sie weg, das Insulin steht falsch und Werte fehlen ohne Hinweis', `
const i=SPRUNG.findIndex(x=>x[0]==="Erster Start");document.querySelector('#sprung [data-i="'+i+'"]').click();
k("schritt");k("insulin","Fiasp");k("schritt");k("wert","Basalrate");tipp("0,8");k("wertspeichern");k("raus");k("rein");
const heute=txt();pruefe("Willkommen, Fiasp gewählt, Basalrate eingetragen, kurz zum Startbildschirm, App wieder geöffnet","Einrichtung geht weiter oder Heute sagt, dass noch etwas fehlt",S.blatt||heute.slice(48,230),S.blatt==="einrichten"||/Einrichtung|fehl/i.test(heute));
if(S.blatt!=="einrichten"){k("tab","einstellungen");pruefe("Einstellungen, Insulin in der Pumpe","Fiasp",(txt().match(/Insulin in der Pumpe (\\S+)/)||[])[1],/Insulin in der Pumpe Fiasp/.test(txt()));
k("tab","heute");k("verbinden");k("suchen");await w(1700);const h=txt();pruefe("Sensor verbunden, 6 von 7 Werten fehlen","Heute zeigt, dass Werte fehlen","Heute: "+h.slice(48,190)+" ... in der Datei: "+datenDatei().werte.length+" von 7 Werten, Insulin "+datenDatei().insulin.at(-1).name,/fehl/i.test(h));}`);
