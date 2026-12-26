import { beweis } from './lauf.mjs';
await beweis('Nichts geändert, trotzdem „Geändert.“ und „Neu seitdem: 1 Eintrag“', `
lage("normal");k("tab","daten");k("vorbereiten");await w(1250);k("gesendet","AirDrop");const v=datenDatei().eintraege.find(e=>e.id==="1");k("tab","verlauf");k("oeffne",1);k("aendern");k("fragen");k("ja");const m=S.meldung,n=datenDatei().eintraege.find(e=>e.id==="1");k("tab","daten");const s=txt().match(/Neu seitdem (.*?) Bitte/)[1];
pruefe("Datei gesendet, dann Eintrag geöffnet, „Änderung speichern“, „Speichern“, ohne etwas zu ändern. Datei gleich: "+(JSON.stringify(v)===JSON.stringify(n)),"Neu seitdem: nichts",m+" Neu seitdem: "+s,s==="nichts");`);
