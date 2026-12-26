// Am PC: Eine neue Nummer liegt immer über jeder, die es in der Welt schon gibt. Sonst gehört ein neuer Umstand zu einer alten Notiz, und beim Löschen verschwinden zwei auf einmal (Fund fuzz 8303)
import { beweis } from './gemein.mjs';
await beweis('Nummern nie doppelt', `
const alle=()=>[...W.eintraege,...W.geloescht,...W.notizen,...W.umstaende].map(x=>x.id),doppelt=l=>l.filter((x,i)=>l.indexOf(x)!==i);
for(const b of [...document.querySelectorAll("#sprung button")]){const name=b.textContent;nr=88;b.click();const davor=JSON.stringify(W.umstaende);S=start();zeichne();if(!W.eintraege.length&&!Object.keys(W.werte).length)continue;
 const max=Math.max(...alle(),...W.fav.map(f=>f.id));if(nr<max)pruefe(name,"Zähler mindestens "+max,nr,false);
 for(let i=0;i<4;i++){k("notiz");k("notizart",["sport","krank","stress","alkohol"][i]);k("notizok");if(S.frage)k("ja")}
 k("eintragen");k("art","Korrektur");tipp("1");k("fragen");k("ja");fertig();
 const alt=JSON.parse(davor);pruefe(name+": vier Notizen und eine Dosis dazu","keine Nummer doppelt, alte Umstände unverändert",JSON.stringify(doppelt(alle())),!doppelt(alle()).length&&JSON.stringify(W.umstaende.slice(0,alt.length))===davor);
}
[...document.querySelectorAll("#sprung button")].find(b=>b.textContent==="Notizen in Daten").click();k("notiz");k("notizart","sport");k("notizok");const n=W.notizen.length;k("tab","daten");k("notizoeffne",W.notizen.at(-1).id);k("notizweg");k("ja");pruefe("neue Notiz wieder gelöscht","eine weniger",W.notizen.length-n,W.notizen.length===n-1);
`);
