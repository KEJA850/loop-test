import { beweis } from './lauf.mjs';
await beweis('tag-6: Nichts geändert, zählt trotzdem als Änderung', `
lage("normal");k("tab","verlauf");k("oeffne",5);k("abbruch");k("zeit","abbruch");zeit(1080+0-0>S.max?S.max:Math.min(S.max,Math.max(S.vmin,S.vor+60)));k("zeitok");tipp("4");k("abbruchok");
k("tab","daten");k("vorbereiten");await w(1300);k("gesendet","AirDrop");const n0=neuSeitdem();
k("tab","verlauf");k("oeffne",5);k("abbruch");const f0=eintrag(5).frueher.length;k("abbruchok");const m=S.meldung;
pruefe("„Abbruch berichtigen“ geöffnet, nichts verstellt, „Speichern“","„Nichts geändert.“, kein neuer Stand, Neu seitdem: nichts",m+" | neue Stände: "+(eintrag(5).frueher.length-f0)+" | Neu seitdem: "+n0+" -> "+neuSeitdem(),eintrag(5).frueher.length===f0&&/Nichts geändert/.test(m));
lage("normal");k("tab","verlauf");k("oeffne",4);k("aendern");k("verz");tipp("0,5");k("feld","std");tipp("2");k("verz");k("fragen");const f=frageText();k("ja");
pruefe("Korrektur 1,0 IE: „Teil verzögert“ an, 0,5 und 2 getippt, wieder aus, speichern","„Nichts geändert.“, kein neuer Stand",f+" | "+S.meldung+" | neue Stände: "+(eintrag(4).frueher||[]).length,/Nichts geändert/.test(S.meldung)&&!eintrag(4).frueher);
`);
