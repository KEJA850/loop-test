// Hinweis „Dein Zucker steigt“: Der Satz „Es ist nichts eingetragen.“ steht über einer Liste mit Einträgen
import { beweis } from './gemein.mjs';
await beweis('Dein Zucker steigt', `
lage("vergessen");const t=txt(),h=t.match(/Dein Zucker steigt.*?Eintragen/)[0],l=t.slice(t.indexOf("Letzte Einträge"),t.indexOf("Nur was du hier"));
pruefe("Heute, Lage „Zucker steigt, nichts eingetragen“","der Satz passt zur Liste darunter, zum Beispiel „Dazu ist nichts eingetragen.“",h+" || "+l,!/Es ist nichts eingetragen/.test(h)||!/IE/.test(l));
`);
