import { beweis } from './lauf.mjs';
await beweis('Mitteilung "keine Zuckerwerte" sagt nicht, dass man die App öffnen soll', `
lage("alt");S=start({ansicht:"sperre"});zeichne();const m=T.querySelector(".mitteilung")?.innerText.replace(/\\s+/g," ")||"keine";
pruefe("Mitteilung auf dem Sperrbildschirm","mit: Bitte die App einmal öffnen (Lücken im Ablauf Nr. 9, Loop-Funktionen Zeile 239)",m,/(öffne|öffnen)/i.test(m));`);
