import { beweis } from './lauf.mjs';
await beweis('Nach einem App- oder iOS-Update zeigt Daten „Änderungen“, obwohl sie nichts eingetragen hat', `
lage("normal");k("tab","daten");k("vorbereiten");await w(1300);k("gesendet","Nachrichten");k("testende");const vor=(k("abbrechen"),txt().match(/Neu seitdem (\\S+)/)[1]);
W.ende=2;W.endeStand=endeStand();
const alt=datenDatei;datenDatei=()=>{const d=alt();d.app={...d.app,bau:"2",ios:"26.3"};return d};zeichne();
const nach=txt().match(/Neu seitdem (\\S+)/)[1];k("testende");
pruefe("Gesendet, Kevin hat bestätigt, dann nur iOS oder die App aktualisiert (Feld app.bau, app.ios)","Neu seitdem: nichts, Schritt 3 bleibt","vorher „"+vor+"“, danach „"+nach+"“, Schritt "+(W.ende+1),nach===vor&&W.ende===2);datenDatei=alt;`);
