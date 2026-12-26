import { beweis } from './gemein.mjs';
await beweis('Vorzeitig abgebrochen: Menge, die es zu dieser Zeit nicht geben kann, geht ohne Hinweis durch', `
const los=m=>{leer();mahl("60","6",um(11,0),{verz:["3","3"]});fertig();const e=neuest();oeffne(e.id);k("abbruch");k("zeit","abbruch");uhrStellen(um(12,0));k("zeitok");tipp(m);const t=bl(),zu=q("abbruchok").disabled,h=!!T.querySelector(".blatt .warn");if(!zu)k("abbruchok");return {t,zu,h,du:eintrag(e.id).du,datei:JSON.stringify(D().eintraege[0].verzoegert)}};
let r=los("1,5");pruefe("6 IE ab 11:00, davon 3 sofort und 3 über 3 h, Abbruch 12:00, getippt 1,5 IE (nur der spätere Teil)","Hinweis: Der Sofortteil von 3 IE war da längst abgegeben","gesperrt "+r.zu+", Hinweis "+r.h+", gespeichert "+r.du+" IE, "+r.datei,r.zu||r.h);
r=los("5,5");pruefe("dasselbe mit 5,5 IE, nach 1 von 3 Stunden sind höchstens rund 4 IE möglich","Hinweis","gesperrt "+r.zu+", Hinweis "+r.h+", gespeichert "+r.du+" IE",r.zu||r.h);
r=los("4");pruefe("Gegenprobe 4 IE","geht ohne Hinweis","gesperrt "+r.zu+", Hinweis "+r.h,!r.zu&&!r.h);`);
