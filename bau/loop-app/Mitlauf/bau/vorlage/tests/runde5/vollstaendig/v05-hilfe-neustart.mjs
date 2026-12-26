import { beweis } from './lauf.mjs';
await beweis('Hilfe: Wegwischen, Neustart und Flugzeug fehlen', `
lage("normal");k("tab","einstellungen");const h=T.querySelector(".inhalt .hinweis").innerText.replace(/\\s+/g," "),alle=(k("tipps"),T.querySelector(".blatt").innerText);
for(const [n,re] of [["App nicht wegwischen",/wisch/i],["Nach einem Neustart App öffnen",/neustart|neu (ge)?start/i],["Im Flugzeug Bluetooth an lassen",/flug/i]])pruefe(n,"steht im Blatt Geräte und Werte (Hilfe)",re.test(alle)?"ja":"nein",re.test(alle));
const t=alleTexte();pruefe("Neustart oder Flugzeug irgendwo in "+t.length+" Ansichten","mindestens einmal",t.filter(x=>/neustart|neu (ge)?start|flug/i.test(x[1])).length+" mal",t.some(x=>/neustart|neu (ge)?start|flug/i.test(x[1])));`);
