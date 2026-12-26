// Gegenproben zu tag-4, tag-5, tag-8
import { beweis } from './gemein.mjs';
await beweis('Vorzeitig beendet, Rat ohne Knopf, Gegen Unterzucker', `
leer();weniger("0,4","2",JETZT-120);let id=neuest().id;oeffne(id);k("laeuft",id);pruefe("Umstellung endet genau jetzt","gesperrt mit Satz",bl(),q("zeitok").disabled&&/war es sowieso zu Ende/.test(bl()));k("vor","+5");pruefe("5 Minuten früher","geht",q("zeitok").disabled,!q("zeitok").disabled);
leer();weniger("0,4","4",um(11,0));S=start();zeichne();k("laeuft");pruefe("Umstellung läuft noch","jetzt beenden geht",q("zeitok").disabled,!q("zeitok").disabled);
leer();pausiert(um(11,0));S=start();zeichne();k("laeuft");pruefe("Pause läuft","„Läuft wieder“ jetzt geht",q("zeitok").disabled,!q("zeitok").disabled);
leer();weniger("0,4","4",um(8,0));let f=weniger("1,4","1",um(11,0),{mehr:1});pruefe("Laufendes Weniger wird abgelöst, der Knopf ist da","zuerst auf „Vorzeitig beendet“",f,/zuerst auf „Vorzeitig beendet“/.test(f));
f=weniger("0,2","1",um(9,0));pruefe("Nachtrag in das abgelöste Weniger","löschen und neu eintragen",f,/lösch es danach im Verlauf und trag es mit der richtigen Dauer neu ein/.test(f));
leer();W.eintraege=[{id:62,typ:"Pumpe",art:"Mehr",rate:1.4,zeit:um(16,0)-1440,eingabe:0,text:"1,40 IE/h",bis:um(17,0)-1440},{id:61,typ:"Pumpe",art:"Weniger",rate:.4,zeit:um(10,0)-1440,eingabe:0,text:"0,40 IE/h",bis:um(20,0)-1440}];f=weniger("0,2","1",um(14,0)-1440);pruefe("dasselbe, das ältere begann vor mehr als 24 Stunden","Notiz an Kevin",f,/Kevin eine Notiz/.test(f)&&!/trag es/.test(f));
const st=()=>S.hypo+" "+S.tempo;
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Mahlzeit");k("art","Korrektur");k("art","Pumpe");k("art","Nur Essen");pruefe("Umweg über alle Arten","an, schnell",st(),st()==="true schnell");k("hypo");k("art","Mahlzeit");k("art","Nur Essen");pruefe("von Hand ausgeschaltet, nochmal Umweg","bleibt aus, normal",st(),st()==="false normal");
leer();k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("art","Mahlzeit");pruefe("bei „Mahlzeit“","aus, normal",st(),st()==="false normal");
`);
