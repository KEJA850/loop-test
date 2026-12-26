import { beweis } from './lauf.mjs';
await beweis('Vergessene frühere Pumpenänderung lässt sich nicht nachtragen, die App rät zu einer falschen Zeit', `
const pause=()=>{k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");k("zeit","eintrag");k("vor","60");k("zeitok");k("fragen");k("ja");k("laeuft");k("vor","30");k("zeitok");k("ja");};
const weniger=mal=>{k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("0,4");k("feld","dauer");tipp("1");k("zeit","eintrag");for(let i=0;i<mal;i++)k("vor","+60");k("zeitok");};
lage("normal");pause();pruefe("Pause notiert","11:41 bis 12:11",spanne(pumpen()[0]),spanne(pumpen()[0])==="11:41 bis 12:11");
weniger(4);const s=T.querySelector(".blatt .aktion").innerText.replace(/\\s+/g," ");
pruefe("Danach fällt ihr ein: Basal 0,40 von 08:41 bis 09:41, überschneidet sich mit nichts","Lässt sich notieren",s,!q("fragen").disabled);
lage("normal");pause();weniger(1);k("zeit","eintrag");k("vor","+5");k("vor","+5");k("zeitok");pruefe("Gegenprobe: 11:31 bis 12:31 überschneidet sich mit der Pause","gesperrt",q("fragen").disabled,q("fragen").disabled);`);
