// Einen Wert öffnen, nichts ändern, „Gilt seit“ auf Testbeginn stellen und speichern. Danach muss er sich wieder öffnen lassen
import { beweis } from './lauf.mjs';
await beweis('Wert mit „Testbeginn“ bestätigt: Lässt er sich danach noch öffnen?', `
for(const n of ["Basalrate","Korrekturfaktor","Maximaler Bolus"]){
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert",n);k("zeit","wert");k("vor",String(JETZT-TESTBEGINN));k("zeitok");k("wertspeichern");const frage=txt().match(/Gilt seit: [^A-Z]*/)?.[0];k("ja");const danach=S.blatt;
let fehler="";const alt=window.onerror;window.onerror=m=>{fehler=m;return true};sperrBis=0;q("wert",n).click();window.onerror=alt;
pruefe(n+", nach dem Speichern ("+frage+") nochmal antippen","Blatt „"+n+"“ geht auf",T.querySelector(".blatt h3").textContent+(fehler?" | "+fehler:""),T.querySelector(".blatt h3").textContent===n&&!fehler);}
`);
