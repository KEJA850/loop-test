import { beweis } from './lauf.mjs';
await beweis('Zwei Pumpenänderungen gleichzeitig gespeichert', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","60");k("zeitok");k("fragen");k("ja");
k("laeuft");k("vor","30");k("zeitok");k("ja");
k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("1,5");k("feld","dauer");tipp("3");k("zeit","eintrag");k("vor","60");k("vor","+60");k("zeitok");
const gesperrt=q("fragen").disabled,hinweis=T.querySelector(".warn")?.innerText||"kein Hinweis";
pruefe("Mehr Basal 10:41 bis 13:41 bei notierter Pause 11:41 bis 12:11","gesperrt oder Hinweis auf die Pause","gesperrt: "+gesperrt+", "+hinweis,gesperrt||hinweis!=="kein Hinweis");
if(!gesperrt){k("fragen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");const p=W.eintraege.filter(e=>e.typ==="Pumpe"&&abs(e)>=0).sort((a,b)=>abs(a)-abs(b));
pruefe("Rückfrage nennt die Pause","ja",f,/11:41/.test(f));
pruefe("Zeiträume im Verlauf","überschneiden sich nicht",p.map(e=>name(e)+" "+spanne(e)).join(" | "),p.every((e,i)=>!i||p[i-1].bis<=abs(e)))}`);
