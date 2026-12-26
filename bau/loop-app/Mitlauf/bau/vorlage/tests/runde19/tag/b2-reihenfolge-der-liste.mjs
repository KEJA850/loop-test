// Zwei Listen folgen dem Eintippen statt der Uhrzeit
import { beweis } from './gemein.mjs';
await beweis('Dosen in der Rückfrage nach Uhrzeit', `
const liste=reihe=>{lage("normal");leer();for(const [m,d] of reihe)mahl("",d,um(12,m),{kor:1});S=start();zeichne();k("eintragen");k("art","Korrektur");tipp("2");zeitSetzen(um(12,31));k("fragen");return (fr().match(/In dieser Zeit sind schon.*?\\)\\./)||["?"])[0]};
const a=liste([[11,"1"],[16,"4"],[21,"3"]]),b=liste([[21,"3"],[11,"1"],[16,"4"]]);
pruefe("Dieselben drei Dosen in zwei Reihenfolgen eingetippt, dann eine vierte um 12:31","beide Male derselbe Satz, das Früheste zuerst: 12:11, 12:16, 12:21",a+" || "+b,a===b&&/12:11.*12:16.*12:21/.test(a));
lage("alt");leer();W.lage="alt";W.sensor=true;S=start();zeichne();k("fingertest");tipp("150");k("fingerok");const tu=(d,m)=>{mahl("",d,um(12,m),{kor:1});fertig()};tu("1",31);tu("2",36);tu("3",41);oeffne(W.eintraege.find(e=>e.typ==="Zucker").id);k("loeschen");const c=fr();
pruefe("Fingertest löschen, auf dem drei Vergleiche beruhen (12:31, 12:36, 12:41)","„Für die Dosen von 12:31, 12:36 und 12:41 …“, so wie im Umbauplan bei T17",c.split("doppelt drinsteht. ")[1]||c,/von 12:31, 12:36 und 12:41/.test(c));
`);
