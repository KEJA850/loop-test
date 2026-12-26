import { beweis } from '../../beweise/lauf.mjs';
await beweis('Nein beim Hinweis aendert den angezeigten Zucker', `
lage("vergessen");const a=T.querySelector(".zucker").innerText.replace(/\\s+/g," ");k("hinweisweg");const b=T.querySelector(".zucker").innerText.replace(/\\s+/g," ");
pruefe("Zucker nach Tipp auf Nein","gleich wie vorher: "+a,b+" und Meldung: "+T.querySelector(".fertig")?.innerText,a===b);`);
