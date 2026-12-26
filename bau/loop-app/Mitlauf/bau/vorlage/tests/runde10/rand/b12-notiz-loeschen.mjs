// Gesendete Notiz geändert, dann gelöscht: „Kevin bekommt sie dann nicht.“ Er hat sie aber schon
import { beweis } from './lauf.mjs';
await beweis('Notiz schreiben, senden, ein Wort ändern, löschen', `
const schreib=t=>{const a=T.querySelector("textarea");a.value=t;a.dispatchEvent(new Event("input",{bubbles:true}))};
k("notiz");schreib("Die Kurve war weg.");k("notizok");k("tab","daten");k("vorbereiten");await w(1200);k("gesendet","AirDrop");
k("notizoeffne",W.notizen[0].id);k("notizweg");const a=T.querySelector(".frage p").innerText;pruefe("nur gesendet","Kevin hat sie schon bekommen.",a,/schon bekommen/.test(a));k("nein");
schreib("Die Kurve war kurz weg.");k("notizok");k("notizoeffne",W.notizen[0].id);k("notizweg");const b=T.querySelector(".frage p").innerText;pruefe("gesendet, danach geändert","sagt, dass Kevin die alte Fassung hat",b,!/^Kevin bekommt sie dann nicht\\.$/.test(b.trim()));
`);
