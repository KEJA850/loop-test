import { beweis } from './lauf.mjs';
await beweis('Ablauf nach 90 Tagen: Auf Heute warnt nichts davor', `
const heute=LAGEN.map(l=>{lage(l);S=start();zeichne();return [l,T.querySelector(".wichtig")?.innerText.replace(/\\s+/g," ")||""]}),t=heute.filter(x=>/läuft .*ab|abgelaufen|läuft aus/i.test(x[1]));
pruefe("Hinweis auf Heute in allen "+LAGEN.length+" Situationen","Diese Version läuft am ... ab",t.map(x=>x[0]).join(", ")||"in keiner Situation",t.length>0);
lage("normal");S=start({blatt:"meldungen",zurueck:"geraete"});zeichne();pruefe("Seite Meldungen","auch: App läuft bald ab",[...T.querySelectorAll(".blatt .liste b")].map(e=>e.innerText).join(", "),/läuft .*ab/i.test(txt()));
const u=heute.find(x=>x[0]==="update")[1];pruefe("Hinweis Neue Version","(nur Anzeige)",u,true);`);
