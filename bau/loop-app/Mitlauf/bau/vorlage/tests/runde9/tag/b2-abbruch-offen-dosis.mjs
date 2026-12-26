import { beweis } from './lauf.mjs';
await beweis('Abbruch noch offen, nächste Dosis: Die Rückfrage sagt nichts, und auf Heute verschwindet der Hinweis', `

lage("normal");verz("50","6","3","2",60);k("fertig");pause(30);wieder(20);
const f=mahl("45","4"),t=glatt(f.text);k("fertig");
pruefe("Rückfrage zur nächsten Dosis","erinnert an den offenen Abbruch von 11:41, sonst rechnet Loop falsch",t,/11:41/.test(t)&&/[Aa]bbruch|abgebrochen/.test(t));
k("eintragen");k("art","Nur Essen");tipp("10");k("fragen");
pruefe("Heute nach zwei weiteren Einträgen","„Abbruch noch eintragen“ steht noch da",T.querySelectorAll(".liste")[0].innerText.replace(/\\s+/g," "),/Abbruch noch eintragen/.test(T.innerText));
`);
