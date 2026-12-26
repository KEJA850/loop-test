// Handbuch S. 209 (tech_ch.txt:9469-9482): Der Alarm kommt erst, wenn 3 bis 5 E fehlen. Bei 5 E höchstens 35 Minuten nach dem Bolus, sonst muss der Rest als Basalinsulin dazukommen, höchstens 5,5 Stunden.
// Eine Pumpendosis in dieser Zeit vor der Pause kam vielleicht nicht ganz an. Nur ein Satz in der Rückfrage zu „Pausiert“ und zu 100 % weniger, nichts Offenes
import { beweis } from './gemein.mjs';
await beweis('Pause nach verstopftem Pod: Die Dosis davor wird genannt', `globalThis.MIT_PROZENT=1;
W.werte.Basalrate=[[0,"1,00"]];const leer1=()=>{leer();W.werte.Basalrate=[[0,"1,00"]]},SATZ=/War der Pod verstopft oder ausgefallen, kam/,HALT="Halt dich an deinen Plan vom Diabetesteam.";
const null100=t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("1");zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
// Dosis, Minuten vor der Pause, Satz ja oder nein. Basalrate 1,00 IE/h
const ZEITEN=[["5",0,1],["5",20,1],["5",35,1],["5",40,0],["8",35,1],["8",40,0],["4",60,1],["4",90,1],["4",100,0],["2",180,1],["2",220,0],["1",270,1],["1",280,0]];
for(const [d,m,soll] of ZEITEN)for(const [wie,tu] of [["Pausiert",pausiert],["100 % weniger",null100]]){leer1();mahl("45",d,um(11,41)-m);fertig();const id=neuest().id,f=tu(um(11,41));oeffne(id);const b=bl(),h=(S=start(),zeichne(),txt());
 pruefe(wie+", Dosis "+d+" IE, "+m+" Min. davor",soll?"ein Satz, danach nichts offen":"kein Satz",f+(soll?" >>> "+b.slice(0,160):""),SATZ.test(f)===!!soll&&(!soll||f.includes("die Dosis von "+uhr(um(11,41)-m)+" ("+d+",0 IE) vielleicht nicht ganz an. Kam nichts an, tipp danach im Eintrag auf „Eintrag ändern“ und „Nur Essen“. Weißt du es nicht, schreib Kevin eine Notiz. "+HALT)&&!/nachspritz/i.test(f))&&!/Noch offen/.test(b)&&!/klären/.test(h))}
let f;leer1();mahl("45","5",um(11,31),{pen:1});fertig();f=pausiert(um(11,41));pruefe("Dosis vom Pen","kein Satz",f,!SATZ.test(f));
leer1();mahl("","3",um(11,31),{kor:1});fertig();f=pausiert(um(11,41));pruefe("Korrektur","Weg „Eintrag löschen“",f,/Kam nichts an, tipp danach im Eintrag auf „Eintrag löschen“/.test(f));
leer1();mahl("45","3",um(10,41));fertig();mahl("30","1",um(11,21));fertig();f=pausiert(um(11,41));pruefe("Zwei kleine Dosen, zusammen unter 5 IE","beide",f,/kamen die Dosen von 10:41 \\(3,0.IE\\) und 11:21 \\(1,0.IE\\) vielleicht nicht ganz an/.test(f));
leer1();mahl("45","4",um(9,41));fertig();mahl("30","4",um(10,41));fertig();f=pausiert(um(11,41));pruefe("Zwei Dosen, mit der früheren wäre der Alarm längst gekommen","nur die spätere",f,/die Dosis von 10:41 \\(4,0.IE\\)/.test(f)&&!/09:41/.test(f));
leer1();mahl("45","4",um(11,21));fertig();mahl("30","2",um(12,1));fertig();f=pausiert(um(11,41));pruefe("Eine Dosis davor, eine danach","zwei Sätze, jede in ihrem",f,/Um 12:01 hast du 2,0.IE mit der Pumpe eingetragen/.test(f)&&/die Dosis von 11:21 \\(4,0.IE\\)/.test(f)&&!/die Dosis von 12:01/.test(f));
leer1();mahl("45","4",um(11,31));fertig();f=weniger("50","1",um(11,41),{});pruefe("50 % weniger","kein Satz",f,!SATZ.test(f));
`);
