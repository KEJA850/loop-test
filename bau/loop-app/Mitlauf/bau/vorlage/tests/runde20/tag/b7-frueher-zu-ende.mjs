import { beweis } from '../../beweise/lauf.mjs';
await beweis('Nachtragen, was schon früher zu Ende war: Bei 0 IE/h nennt die Meldung den Weg, bei „Weniger“, „Mehr“ und beim verzögerten Bolus nicht', `
const grund=()=>T.querySelector(".blatt .aktion").innerText.replace(/\\s+/g," "),um=n=>{k("zeit","eintrag");for(let i=0;i<n;i++)k("vor","+60");k("zeitok")};
globalThis.MIT_PROZENT=1;
for(const [art,p] of [["Weniger","100"],["Weniger","50"],["Mehr","30"]]){lage("normal");k("eintragen");k("art","Pumpe");k("pumpe",art);tipp(p);k("feld","dauer");tipp("0,75");um(2);pruefe(art+" "+p+" %, nach 45 Minuten an der Pumpe beendet","nennt „Vorzeitig beendet“",grund(),/Vorzeitig beendet/.test(grund()))}
lage("normal");k("eintragen");tipp("60");k("feld","dosis");tipp("4");k("verz");tipp("1");k("feld","std");tipp("0,75");um(3);pruefe("Verzögerter Bolus, nach 45 Minuten abgebrochen","nennt „Vorzeitig abgebrochen“",grund(),/Vorzeitig abgebrochen/.test(grund()));`);
