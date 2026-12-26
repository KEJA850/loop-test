import { beweis } from './lauf.mjs';
await beweis('Pod-Ausfall: Stunden ohne Insulin lassen sich nicht eintragen, der einzige passende Knopf verbietet es', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");const b=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Text bei Pausiert","gilt auch für Pod leer, Pod-Fehler oder Pod abgelaufen",b.match(/Nur wenn du.*?hast\\./)?.[0]||b,!/^Nur wenn/.test(b.match(/Nur wenn du.*?hast\\./)?.[0]||""));
const t=[...alleTexte(),["Pumpe pausiert",b]],re=/pod[- ]?(wechsel|ausfall|fehler)|neuen? pod|pod (leer|abgelaufen|gewechselt)/i;pruefe("Podwechsel oder Pod-Ausfall in "+t.length+" Ansichten","irgendwo ein Satz, ob man das einträgt",t.filter(x=>re.test(x[1])).length+" mal",t.some(x=>re.test(x[1])));`);
