// 2 IE um 10:01, Pod um 10:31 gewechselt und notiert, Pause um 11:01 (zum Beispiel Duschen). Der Pod, der jetzt pausiert, hat die 2 IE nie abgegeben
import { beweis } from './gemein.mjs';
await beweis('Pod verstopft: Dosis aus dem alten Pod', `
for(const kor of [0,1])for(const reihe of ["Dosis, Pod, Pause","Pod, Pause, Dosis"]){lage("normal");leer();let f="";for(const x of reihe.split(", ")){if(x==="Dosis"){const t=mahl("30","2",um(10,1),{kor});fertig();f+=" || Dosis: "+t}else if(x==="Pod")podNotiz(um(10,31));else f+=" || Pause: "+pausiert(um(11,1))}
 const e=W.eintraege.find(e=>e.du);oeffne(e.id);const t=bl();pruefe((kor?"Korrektur":"Mahlzeit")+", "+reihe,"kein Satz, dass die Dosis von 10:01 vielleicht nicht ankam",(f+" || Eintrag: "+t).slice(0,1400),!/verstopft/.test(f+t))}
// Gegenprobe: ohne Podwechsel muss der Satz kommen
lage("normal");leer();mahl("30","2",um(10,1));fertig();const f=pausiert(um(11,1));pruefe("ohne Podwechsel","Satz kommt",f,/verstopft/.test(f));
`);
