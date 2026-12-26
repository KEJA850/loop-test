// Zwei seltene Lagen aus T13: Das Protokoll ließ sich nicht lesen. Einmal gab es noch einen Stand davor, einmal keinen
import { beweis } from './gemein.mjs';
await beweis('Protokoll nicht lesbar', `
const waehl=l=>{LAGE.value=l;LAGE.dispatchEvent(new Event("change"))},t=()=>txt().replace(/\\s+/g," ");
waehl("luecke");pruefe("ein älterer Stand war lesbar, Seite Heute","Satz mit „Verstanden“, alles andere wie immer",t().slice(0,200),/Deine letzte Änderung fehlt vielleicht\\. Schau im Verlauf nach\\./.test(t())&&/Verstanden/.test(t())&&!!q("eintragen")&&!!q("tab","verlauf"));
k("tab","verlauf");k("tab","heute");pruefe("in den Verlauf und zurück","steht noch da",t().slice(0,120),/fehlt vielleicht/.test(t()));k("hinweisweg");pruefe("„Verstanden“","ist weg, ohne weitere Meldung",t().slice(0,120),!/fehlt vielleicht/.test(t())&&!/ausgeblendet/.test(t()));
waehl("unlesbar");pruefe("kein Stand lesbar","nur der Satz und ein Knopf: kein Eintragen, keine Reiter, keine Einrichtung, keine Zahl",t(),/Deine Einträge lassen sich gerade nicht lesen\\. Lösch die App nicht, schreib Kevin\\. Dateien an Kevin senden/.test(t())&&[...T.querySelectorAll("[data-tu]")].filter(b=>b.dataset.tu!=="raus").length===1&&!/Willkommen|mg.dL/.test(t()));
k("raus");k("rein");pruefe("App verlassen und wieder öffnen","dasselbe",t(),/nicht lesen/.test(t())&&!q("eintragen"));k("vorbereiten");await new Promise(r=>setTimeout(r,1300));pruefe("„Dateien an Kevin senden“","Teilen mit 4 Dateien",t(),/4 Dateien/.test(t())&&!/Tage/.test(t()));
`);
