import { beweis } from './lauf.mjs';
await beweis('rand-3 und rand-4: Nach dem Update einmal öffnen, nach einer Pause zwei Tage markieren', `
lage("update");const u=T.querySelector(".wichtig").innerText.replace(/\\s+/g," ");pruefe("Zeit für ein Update","danach einmal öffnen",u,/öffne Loop Test danach einmal/.test(u));
lage("normal");k("tab","einstellungen");k("tipps");const t=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");pruefe("Damit nichts fehlt","bei beiden Zeilen: danach zwei Tage markieren",t.slice(-330),(t.match(/Danach die ersten zwei Tage im Verlauf markieren/g)||[]).length===2);`);
