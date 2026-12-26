import { beweis } from './lauf.mjs';
await beweis('Test beenden: Der Haken "Letzte Datei senden" bleibt für immer, auch wenn danach neue Einträge kommen', `
const blattKnopf=t=>{sperrBis=0;T.querySelector('.blatt [data-tu="'+t+'"]').click()};
lage("normal");k("tab","daten");k("testende");blattKnopf("vorbereiten");await w(1300);k("gesendet","AirDrop");blattKnopf("abbrechen");
k("tab","heute");dosis("45","4");k("fragen");k("ja");k("fertig");const neu=W.eintraege[0];
pruefe("Nach dem Senden neuer Eintrag","-",name(neu)+", "+neu.du+" IE",true);
k("tab","daten");k("testende");const s=T.querySelector(".schrittliste .jetzt").innerText.replace(/\\s+/g," ");
pruefe("Test beenden wieder geöffnet","wieder Schritt 1: Letzte Datei senden",s,/Letzte Datei senden/.test(s));
if(q("bestaetigt")){k("bestaetigt");k("ja");const e=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");pruefe("Danach steht da","Warnung: Es gibt Einträge, die Kevin nicht hat",e.slice(-170),/noch nicht|nicht gesendet|nicht hat/.test(e))}`);
