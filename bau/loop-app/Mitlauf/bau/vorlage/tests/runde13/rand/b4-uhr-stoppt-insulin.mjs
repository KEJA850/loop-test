// Handbuch S. 110: Wer am DASH die Uhr oder Zeitzone umstellt, muss vorher die Insulinabgabe unterbrechen und danach selbst fortsetzen.
// Bei den Basalraten warnt die App davor. Tut sie es auch bei der Uhr?
import { beweis } from './lauf.mjs';
await beweis('Uhr an der Pumpe umstellen: Sagt die App, dass die Pumpe dabei das Insulin stoppt?', `
const warnt=t=>/(stoppt|unterbr)[^.]*Insulin|Insulin[^.]*(stoppt|unterbr|fortsetz)/i.test(t);
lage("normal");k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");const basal=T.querySelector(".blatt .rumpf").innerText.replace(/\\s+/g," ").slice(0,170);
pruefe("Vergleich: Basalrate ändern","warnt",basal,warnt(basal));
const t=[];const nimm=()=>t.push((T.querySelector(".frage")||T.querySelector(".blatt .rumpf")||T.querySelector(".wichtig")).innerText.replace(/\\s+/g," "));
lage("sommer");nimm();k("pumpenuhr","nein");nimm();k("vor","+60");k("zeitok");nimm();k("ja");
k("tab","einstellungen");k("pumpenuhrblatt");nimm();k("pumpenuhr","ja");nimm();
pruefe("Hinweis, Uhrzeit wählen, Fenster „Uhr an der Pumpe notiert“, Blatt „Uhr an der Pumpe“, „Umgestellt um“","mindestens eine Stelle warnt",t.join(" | "),t.some(warnt));
`);
