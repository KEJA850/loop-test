// „Loop rechnet ab dem Wechsel anders.“ steht da, wenn es stimmt: NovoRapid auf Fiasp. Auch, wenn sie die Zeit des Wechsels zweimal berichtigt
import { beweis } from './lauf.mjs';
await beweis('Insulinwechsel zweimal berichtigt', `
lage("normal");k("tab","einstellungen");
const wechsel=t=>{k("insulinblatt");k("insulin","Fiasp");t.forEach(x=>k("vor",x));k("zeitok");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");return f};
const a=wechsel([]),b=wechsel(["+1440"]),c=wechsel(["+1440"]);
pruefe("1. NovoRapid auf Fiasp, jetzt","mit „Loop rechnet ab dem Wechsel anders.“",a,/anders/.test(a));
pruefe("2. berichtigt auf gestern","mit „Loop rechnet ab dem Wechsel anders.“",b,/anders/.test(b));
pruefe("3. nochmal berichtigt auf vorgestern","mit „Loop rechnet ab dem Wechsel anders.“",c,/anders/.test(c));
`);
