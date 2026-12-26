// „Krank“ oder „Periode“ über mehrere Tage: Das Ende lässt sich nur stundenweise wählen
import { beweis } from './gemein.mjs';
await beweis('Ende einer Notiz über mehrere Tage', `
lage("normal");W.umstaende=[{id:501,art:"krank",beginn:480-2880,ende:null,eingabe:485-2880,geloescht:null}];W.notizen=[{id:500,text:"",zeit:480-2880,seite:"Heute",zucker:"130, stabil",neu:false,umstand:501}];
S=start({ansicht:"daten"});zeichne();k("notizoeffne",500);k("zeit","notizende");const erst=zeitVon(JETZT-S.vor),knoepfe=[...T.querySelectorAll(".blatt [data-tu=vor]")].map(b=>b.innerText);let n=0;if(q("vor","-1440"))while(JETZT-S.vor+1440<=1200-1440&&n<200){k("vor","-1440");n++}while(JETZT-S.vor<1200-1440&&n<200){k("vor","-60");n++}
pruefe("Krank seit vorgestern 08:00, zu Ende gestern um 20:00","Es gibt „−1 Tag“ und „+1 Tag“ wie bei „Gilt seit“","Vorgeschlagen: "+erst+", Knöpfe: "+knoepfe.join(", ")+", Tipps bis gestern 20:00: "+n,knoepfe.some(t=>/Tag/.test(t))&&n<20);
`);
