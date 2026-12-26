// Fehlen bei zwei verzögerten Boli die Abbrüche, nennt die nächste Dosis zuerst den früheren, egal in welcher Reihenfolge sie eingetragen wurden. Bisher fiel das nur in einer Zufallsprobe auf
import { beweis } from './gemein.mjs';
await beweis('Offene Abbrüche der Reihe nach', `
const V=(id,m)=>({id,zeit:m,eingabe:m,typ:"Mahlzeit",g:40,du:4,verz:true,spaeter:2,std:3,tempo:"normal",essvor:0,loop:null,grund:"verz",note:null}),um2=m=>zeitVon(JETZT+m);
for(const reihe of [[-240,-180,-120],[-120,-180,-240],[-180,-240,-120]]){lage("normal");leer();nr=400;reihe.forEach((m,i)=>W.eintraege.unshift(V(401+i,JETZT+m)));nr=410;S=start();zeichne();k("eintragen");tipp("30");k("feld","dosis");tipp("2");k("fragen");const t=T.querySelector(".frage").innerText.replace(/\\s+/g," "),a=t.indexOf("Bolus von "+um2(-240)),b=t.indexOf("Bolus von "+um2(-180));pruefe("eingetragen in der Reihenfolge "+reihe.map(um2).join(", "),um2(-240)+" vor "+um2(-180),t.slice(Math.max(0,a-30),a+240),a>=0&&b>a)}
`);
