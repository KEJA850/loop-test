// Grund „lernt“: „Ab morgen, 09:10 Uhr, geht es los.“ ist ein fester Text. Er steht auch am nächsten Morgen und in alten Einträgen
import { beweis } from './lauf.mjs';
await beweis('Dosis in den ersten 24 Stunden, der Eintrag wird später wieder geöffnet', `
lage("lernt");dosis("45","4");k("fragen");k("ja");k("fertig");
const e=W.eintraege[0];pruefe("Grund","lernt",e.grund,e.grund==="lernt");
// zwei Tage später: Der Eintrag ist jetzt von vorgestern, die ersten 24 Stunden sind vorbei
W.lage="normal";e.zeit=rund(e.zeit)-2880;k("tab","verlauf");k("oeffne",String(e.id));
const t=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Eintrag von vorgestern","kein „Ab morgen“",t.match(/Ab morgen[^.]*\\./)?.[0]||"steht nicht da",!/Ab morgen/.test(t));
`);
