// „Pod gewechselt“ als Notiz, während „Weniger“ und ein verzögerter Bolus liefen: Beides ist an der Pumpe damit abgebrochen, die App sagt nichts
import { beweis } from './gemein.mjs';
await beweis('Pod gewechselt als Notiz', `
const auf=()=>{leer();mahl("60","6",um(12,1),{verz:["3","2"]});fertig();S=start({blatt:"eintragen",art:"Pumpe",pumpe:"Weniger",prozent:true,rate:"30",dauer:"2",vor:JETZT-um(12,6),max:1440});zeichne();k("fragen");k("ja")};
const texte=()=>{const t=W.eintraege.map(e=>{oeffne(e.id);return bl()}).join(" ");S=start();zeichne();return t+txt()};
auf();const vorher=texte();k("notiz");k("notizart","pod");const blatt1=bl();zeitSetzen(um(12,31));const blatt2=bl();k("notizok");const danach=(S.frage?fr():"")+" "+(T.querySelector(".fertig")?.innerText||"");const nachher=texte(),alles=blatt1+blatt2+danach+nachher;
pruefe("Verzögerter Bolus seit 12:01 (6 IE, 3 davon über 2 h), Weniger seit 12:06, „Pod gewechselt“ um 12:31","Irgendwo steht, dass beides damit abgebrochen ist, mit „Vorzeitig abgebrochen“ und „Vorzeitig beendet“ wie beim Insulinwechsel","Meldung: "+danach.trim()+" | Eintrag 12:01: "+(oeffne(W.eintraege.find(e=>e.verz).id),bl().slice(0,330)),/abgebrochen\\. Tipp|ist (damit )?(auch )?abgebrochen|seitdem abgebrochen/.test(alles));
auf();S=start({ansicht:"einstellungen",blatt:"insulinblatt"});zeichne();TU.insulin("Lyumjev");S.vor=JETZT-um(12,31);TU.zeitok();pruefe("Zum Vergleich: Insulinwechsel um 12:31","-",fr().slice(0,520),true);
`);
