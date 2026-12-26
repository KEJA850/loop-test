// Während der Suche (bis 15 Minuten) kommt sie in der App nur mit „Abbrechen“ aus dem Blatt, und das beendet die Suche
import { beweis } from './lauf.mjs';
await beweis('Einrichtung fertig, „Verbinden“ getippt, die Suche läuft bis zu 15 Minuten', `
const frei=()=>[...T.querySelectorAll('[data-tu]')].filter(b=>!b.disabled&&!b.closest("[inert]")&&b.dataset.tu!=="raus").map(b=>b.innerText.trim()+"="+b.dataset.tu);
document.querySelector('#sprung [data-i="0"]').click();W.werte=welt().werte;W.pumpenuhr.gleich=true;S.insulin="NovoRapid";S.schritt=4;zeichne();k("schritt");
const blattText=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Suche läuft","ja",W.suche,W.suche===true);
const andere=frei().filter(x=>!/=abbrechen$/.test(x));
pruefe("Knopf, mit dem sie zu Heute kommt und die Suche weiterläuft","ein Knopf",frei().join(", "),andere.length>0);
pruefe("Im Blatt steht, dass sie nicht warten muss","ja",/nicht warten|weiter|schließen/i.test(blattText)?"ja":"nein: "+blattText,/nicht warten|schließen/i.test(blattText));
k(frei()[0].split("=")[1]);
pruefe("Heute, nachdem sie das Blatt mit dem einzigen Knopf verlassen hat","Sensor wird gesucht",txt().match(/Sensor wird gesucht|Noch kein Sensor verbunden/)?.[0],/Sensor wird gesucht/.test(txt()));
await w(1700);pruefe("danach kommt der Zucker von selbst","122",/122/.test(txt())?"122":"kein Sensor, nichts wird aufgezeichnet",W.sensor);
`);
