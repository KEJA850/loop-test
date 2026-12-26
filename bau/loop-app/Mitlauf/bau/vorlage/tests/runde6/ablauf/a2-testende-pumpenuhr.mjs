import { beweis } from './lauf.mjs';
await beweis('Test beenden: Pumpenuhr nach der letzten Datei berichtigt, trotzdem geht es bis "App löschen"', `
lage("normal");k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","nein");k("vor","+60");k("zeitok");if(S.blatt==="zeit")k("zeitok");
k("tab","daten");k("testende");await senden();k("abbrechen");const kevin=datei();
k("tab","einstellungen");k("pumpenuhrblatt");k("pumpenuhr","ja");for(let i=0;i<24;i++)k("vor","+60");k("zeitok");k("tab","daten");k("testende");
pruefe("Letzte Datei gesendet, danach 'Uhr an der Pumpe: dieselbe, seit gestern 12:41' eingetragen","Schritt 1 'Letzte Datei senden' ist wieder offen","Datei anders als Kevins: "+(datei()!==kevin)+", offen ist Schritt "+(W.ende+1),W.ende===0);
if(W.ende===1){k("bestaetigt");k("ja");pruefe("Weiter mit 'Kevin hat bestätigt'","Warnung 'Lösch die App noch nicht' steht noch da",blattText().slice(-190),/Lösch die App noch nicht/.test(blattText()));}
lage("normal");k("tab","daten");k("testende");await senden();k("abbrechen");k("tab","einstellungen");k("insulinblatt");k("insulin","Fiasp");k("zeitok");k("ja");k("tab","daten");k("testende");pruefe("Gegenprobe: Insulin geändert","Schritt 1 ist wieder offen","Schritt "+(W.ende+1),W.ende===0);`);
