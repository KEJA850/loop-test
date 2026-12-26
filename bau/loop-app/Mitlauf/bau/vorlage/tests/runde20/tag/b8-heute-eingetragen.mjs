import { beweis } from '../../beweise/lauf.mjs';
await beweis('„Wirkt noch“: Unter „Heute eingetragen“ fehlt, was sie heute für gestern eingetragen hat', `
const summe=()=>T.querySelector(".blatt").innerText.replace(/\\s+/g," ").match(/(Heute eingetragen|[^.]{0,40}) Insulin \\(Bolus\\) ([\\d,]+) IE/);
lage("normal");k("wirkt");const a=summe();k("abbrechen");k("eintragen");k("art","Korrektur");tipp("2");k("zeit","eintrag");for(let i=0;i<15;i++)k("vor","+60");k("zeitok");k("fragen");k("ja");k("fertig");k("wirkt");const b=summe();
pruefe("Heute um 12:41 eine vergessene Dosis von gestern, 21:41, eingetragen (2,0 IE)","2 IE mehr, oder die Überschrift sagt, dass es um den Tag geht („Von heute“)",a[1]+": vorher "+a[2]+" IE, danach "+b[2]+" IE",!/Heute eingetragen/.test(b[1])||a[2]!==b[2]);`);
