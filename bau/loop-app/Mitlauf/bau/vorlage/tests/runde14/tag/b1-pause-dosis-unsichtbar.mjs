import { beweis } from './gemein.mjs';
await beweis('Pumpendosis in einer beendeten Pause ist offen, aber Heute, Verlauf und die nächste Dosis sagen nichts', `
const heute=()=>{S=start();zeichne();return txt().split("Letzte Einträge")[1].split("Nur was du")[0]},verl=()=>{S=start({ansicht:"verlauf"});zeichne();return txt().split("Heute Besonderer Tag?")[1].split("Heute Verlauf")[0]};
const MARKE=/noch eintragen|berichtigen|prüfen|Noch offen|klären/i,MAHN=/11:\\d\\d.*(sonst rechnet Loop falsch|steht deine Pumpe als pausiert drin|Noch offen)/;
// Gegenprobe: offener Abbruch wird überall gezeigt
leer();mahl("60","6",um(11,1),{verz:["3","2"]});fertig();pausiert(um(11,31));wieder(um(12,31));
pruefe("Gegenprobe offener Abbruch: Heute, Verlauf, nächste Dosis","überall ein Hinweis",heute()+" | "+verl(),MARKE.test(heute())&&MARKE.test(verl()));
pruefe("Gegenprobe offener Abbruch: Rückfrage zur nächsten Dosis","fehlt noch der Abbruch",mahl("20","2",null),/fehlt noch der Abbruch/.test(W&&S?mahlText:""));fertig();
// Pod verschlossen: 4 IE um 11:41 kamen nie an, Pause 11:31 bis 12:31
leer();mahl("45","4",um(11,41));fertig();const id=neuest().id;pausiert(um(11,31));wieder(um(12,31));oeffne(id);const e=bl();pruefe("Der Eintrag selbst","Noch offen",e,/Noch offen/.test(e));
const h=heute(),v=verl();pruefe("Seite Heute","am Eintrag von 11:41 steht, dass etwas offen ist",h,MARKE.test(h));pruefe("Verlauf","am Eintrag von 11:41 steht, dass etwas offen ist",v,MARKE.test(v));
const f=mahl("20","2",null),w=bl();pruefe("Rückfrage zur nächsten Dosis, eine Stunde später","Hinweis auf 11:41, wie beim offenen Abbruch",f,/11:\\d\\d/.test(f));pruefe("Vergleich mit Loop danach","Noch offen, denn Loop zählt 4 IE mit, die nie ankamen",w,/Noch offen/.test(w));
`.replace('mahl("20","2",null),/fehlt noch der Abbruch/.test(W&&S?mahlText:"")', '...(t=>[t,/fehlt noch der Abbruch/.test(t)])(mahl("20","2",null))'));
