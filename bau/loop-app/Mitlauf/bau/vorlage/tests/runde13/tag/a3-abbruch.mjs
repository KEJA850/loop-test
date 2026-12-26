// Gegenproben zu tag-3 und tag-10
import { beweis } from './gemein.mjs';
await beweis('Abgebrochener Bolus: Menge, Zeit und Pause', `
const los=(m,h,mi,dosis="6",verz=["3","3"])=>{leer();mahl("60",dosis,um(11,0),{verz});fertig();const e=neuest();oeffne(e.id);k("abbruch");k("zeit","abbruch");uhrStellen(um(h,mi));k("zeitok");tipp(m);const w=T.querySelector(".blatt .warn");return (q("abbruchok").disabled?"GESPERRT ":"")+(w?w.innerText.replace(/\\s+/g," "):"kein Hinweis")};
const soll=(was,r,muster)=>pruefe(was,String(muster),r,muster instanceof RegExp?muster.test(r):r===muster);
soll("nur der Sofortteil, 3 statt 4 IE",los("3",12,0),/^Bis 12:00 wären rund 4,0 IE abgegeben gewesen/);
soll("nach 1 Minute 1,5 IE",los("1,5",11,1),"kein Hinweis");soll("nach 2 Minuten 3,05 IE",los("3,05",11,2),"kein Hinweis");soll("3,8 IE um 12:00",los("3,8",12,0),"kein Hinweis");soll("alles, am geplanten Ende",los("6",12,0,"6",["3","1"]),"kein Hinweis");soll("alles verzögert, 1 IE nach 1 von 3 Stunden",los("1",12,0,"3",["3","3"]),"kein Hinweis");soll("mehr als geplant",los("7",12,0),/^GESPERRT Mehr als die geplanten/);
// Hinweis sperrt nicht und verschwindet, wenn die Menge stimmt
los("3",12,0);k("taste","weg");tipp("4");pruefe("auf 4 IE berichtigt","Hinweis weg, Speichern geht",!!T.querySelector(".blatt .warn")+" "+q("abbruchok").disabled,!T.querySelector(".blatt .warn")&&!q("abbruchok").disabled);
// Beginn danach verschoben: Menge und Zeit passen nicht mehr zusammen
const abbr=()=>{los("4",12,0);k("abbruchok");return neuest().id};let id=abbr();
oeffne(id);k("aendern");zeitSetzen(um(10,0));k("fragen");soll("Beginn um 1 Stunde nach vorn",fr(),/Bis 12:00 wären rund 5,0.IE.*Abbruch berichtigen/);
id=abbr();oeffne(id);k("aendern");zeitSetzen(um(10,50));k("fragen");soll("Beginn um 10 Minuten nach vorn",fr(),/^(?!.*wären rund).*10:50/);
id=abbr();oeffne(id);k("aendern");k("feld","kh");tipp("55");k("fragen");soll("nur die Gramm geändert",fr(),/^(?!.*(wären rund|Der Abbruch steht|abgebrochen)).*55 g/);
// Abbruch genau zur Zeit der Pause: der Normalfall, kein Hinweis beim Ändern der Gramm
let n=0;const schlecht=[];for(let m=2;m<60;m++){leer();mahl("60","6",um(11,0),{verz:["3","3"]});fertig();const i=neuest().id;pausiert(um(11,m));wieder(um(12,30));oeffne(i);k("abbruch");tipp("4");if(q("abbruchok").disabled)continue;k("abbruchok");oeffne(i);k("aendern");k("feld","kh");tipp("55");if(q("fragen").disabled)continue;k("fragen");n++;if(/schon da abgebrochen|Der Abbruch steht|wären rund/.test(fr()))schlecht.push(m)}
pruefe("Pause 11:02 bis 11:59, Abbruch zur selben Zeit, danach nur Gramm geändert","kein falscher Hinweis",n+" geprüft, falsch: "+(schlecht.join(",")||"keiner"),n>40&&!schlecht.length);
// Beginn so weit nach vorn, dass der Abbruch hinter dem geplanten Ende läge
los("4",11,30,"6",["3","1"]);k("abbruchok");id=neuest().id;oeffne(id);k("aendern");zeitSetzen(um(10,20));k("fragen");soll("Abbruch läge hinter dem geplanten Ende",fr(),/Der Abbruch steht um 11:30, geplant war das Ende dann schon um 11:20\\. Stimmen die Zeiten\\? Tipp danach auf „Abbruch berichtigen“/);
// Verschobener, abgebrochener Bolus bricht einen anderen ab
leer();mahl("30","2",um(8,0),{verz:["1","2"]});fertig();const erst=neuest().id;mahl("60","6",um(11,0),{verz:["3","3"]});fertig();id=neuest().id;oeffne(id);k("abbruch");k("zeit","abbruch");uhrStellen(um(12,0));k("zeitok");tipp("4");k("abbruchok");oeffne(id);k("aendern");zeitSetzen(um(9,30));k("fragen");const f=fr();k("ja");oeffne(erst);
pruefe("Bolus auf 09:30 berichtigt, da lief noch der von 08:00","Die Frage nennt ihn, sein Eintrag auch",f+" | "+bl(),/dein verzögerter Bolus von 08:00 abgebrochen/.test(f)&&/Noch offen: Um 09:30/.test(bl()));
`);
