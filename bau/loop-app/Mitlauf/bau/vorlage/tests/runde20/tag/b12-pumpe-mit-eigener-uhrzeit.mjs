import { beweis } from '../../beweise/lauf.mjs';
await beweis('Sie will nur die Pause eintragen: zuerst 10:41 gewählt, dann „Pumpe“. Was sagt die App danach?', `
const z1=()=>{k("zeit","eintrag");k("vor","+60");k("vor","+60");k("zeitok")};
lage("normal");k("eintragen");z1();k("art","Pumpe");k("pumpe","Pausiert");z1();k("fragen");k("ja");
const m=document.body.innerText.replace(/\\s+/g," ").match(/[^.]*notiert\\.[^.]*\\./);
pruefe("Danach: kein Satz über eine Mahlzeit, die sie nie begonnen hat","Notiert.",(S.meldung||"")+" | Blatt: "+S.blatt+", "+S.art+", kh="+S.kh+", dosis="+S.dosis,!/Mahlzeit/.test(S.meldung||""));`);
