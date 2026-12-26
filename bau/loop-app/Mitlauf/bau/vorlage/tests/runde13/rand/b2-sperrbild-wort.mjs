// T18a und Abschnitt 7 des Umbauplans: Pfeil und Wort stehen gleich auf „Heute“, auf dem Sperrbildschirm und beim Vorlesen
import { beweis } from './lauf.mjs';
await beweis('Wort zum Zucker auf dem Sperrbildschirm', `
for(const [l,wo] of [["niedrig","tief, sinkt"],["steigt","hoch, steigt"],["sinkt3","sinkt sehr schnell"],["normal","stabil"]]){
lage(l);const h=T.querySelector(".zucker").innerText.replace(/\\s+/g," ");k("raus");k("sperren");const s=T.querySelector(".sperrkarte").innerText.replace(/\\s+/g," ");
pruefe(l+", Heute: "+h,"auf dem Sperrbildschirm steht auch „"+wo+"“",s,s.includes(wo));}
`);
