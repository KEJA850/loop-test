// Der Hinweis bei neuer Basalrate schickt zu „Vorzeitig beendet“, auch wenn es den Knopf dort nicht mehr gibt
import { beweis } from './lauf.mjs';
await beweis('„Weniger“ läuft laut Plan 3 Stunden, danach neue Basalrate seit 11:41', `
const pumpe=(art,rate,dauer,vor)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",art);if(rate!=null){tipp(rate);k("feld","dauer");tipp(dauer)}k("zeit","eintrag");for(let i=0;i<vor/5;i++)k("vor","+5");k("zeitok");k("fragen");k("ja")};
const basal=()=>{k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");tipp("0,9");k("zeit","wert");for(let i=0;i<12;i++)k("vor","+5");k("zeitok");k("wertspeichern");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");k("blattzurueck");k("tab","verlauf");return f};
const pr=(n)=>{const f=basal(),h=/Tipp dort danach auf „Vorzeitig beendet“/.test(f),e=W.eintraege.find(x=>x.typ==="Pumpe"&&x.id>10&&x.art==="Weniger");k("oeffne",e.id);const da=!!q("laeuft",e.id);pruefe(n,"Hinweis nur mit Knopf im Eintrag","Hinweis "+(h?"ja":"nein")+", Knopf „Vorzeitig beendet“ "+(da?"ja":"nein")+", "+spanne(e),!h||da)};
lage("normal");pumpe("Weniger","0,4","3",120);pr("läuft noch");
lage("normal");pumpe("Weniger","0,4","3",120);k("laeuft");for(let i=0;i<6;i++)k("vor","+5");k("zeitok");k("ja");pr("Ende 12:11 schon eingetragen");
lage("normal");pumpe("Weniger","0,4","3",120);pumpe("Pausiert",null,null,30);pr("Pause ab 12:11 hat es abgelöst");
`);
