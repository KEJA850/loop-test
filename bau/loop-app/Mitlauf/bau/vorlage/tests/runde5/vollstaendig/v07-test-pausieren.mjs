import { beweis } from './lauf.mjs';
await beweis('Krank oder lange ohne Pumpe: Die Notizen verlangen "Test pausieren", die App kennt das nicht', `
const t=alleTexte();pruefe("Test pausieren in "+t.length+" Ansichten","irgendwo ein Knopf oder Satz",t.filter(x=>/test (kurz )?(pausier|unterbrech|anhalten)|pause vom test/i.test(x[1])).length+" mal",t.some(x=>/test (kurz )?(pausier|unterbrech|anhalten)|pause vom test/i.test(x[1])));
lage("normal");W.eintraege=W.eintraege.filter(e=>abs(e)<0);S=start({ansicht:"verlauf"});zeichne();
pruefe("Heute krank, nichts gegessen, nichts eingetragen: Tag markieren","Knopf Besonderer Tag bei Heute",q("besonders","Heute")?"da":"fehlt, nur bei: "+[...T.querySelectorAll("[data-tu=besonders]")].map(b=>b.dataset.w).join(", "),!!q("besonders","Heute"));`);
