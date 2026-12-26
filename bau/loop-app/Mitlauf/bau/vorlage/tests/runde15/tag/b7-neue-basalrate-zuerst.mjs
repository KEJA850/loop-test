// Neue Basalrate oder anderes Insulin beendet an der Pumpe „Weniger“ und den verzögerten Bolus. Das sagt die App nur, wenn „Weniger“ zuerst eingetragen ist
import { beweis } from './gemein.mjs';
await beweis('Neue Basalrate oder anderes Insulin seit 11:01, Weniger 10:01 bis 13:01 und verzögerter Bolus 10:21 bis 12:21', `
globalThis.MIT_PROZENT=1;const HIN=/beendet|abgebrochen/;
const wen=()=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("50");k("feld","dauer");tipp("3");zeitSetzen(um(10,1));k("fragen");const f=fr();k("ja");return f},verz=()=>{const f=mahl("45","6",um(10,21),{verz:["3","2"]});fertig();return f};
const basal=()=>{S=start({ansicht:"einstellungen"});zeichne();k("werteblatt");k("wert","Basalrate");k("feld","1");tipp("0,9");k("zeit","wert");uhrStellen(um(11,1));k("zeitok");k("wertspeichern");const f=fr();k("ja");return f};
const insulin=()=>{S=start({ansicht:"einstellungen"});zeichne();k("insulinblatt");k("insulin","Lyumjev");uhrStellen(um(11,1));k("zeitok");const f=fr();k("ja");return f};
for(const [n,um1] of [["Neue Basalrate",basal],["Anderes Insulin",insulin]]){
 leer();wen();verz();let f=um1();pruefe(n+" zuletzt (Gegenprobe, ist schon richtig)","nennt beide",f,/ist damit auch beendet: Basal 50 % weniger/.test(f)&&/verzögerter Bolus von 10:21 abgebrochen/.test(f));
 leer();um1();const w=wen(),v=verz();pruefe(n+" zuerst, dann „Weniger“","sagt, dass es seit 11:01 vermutlich zu Ende ist",w,HIN.test(w));pruefe(n+" zuerst, dann der verzögerte Bolus","sagt, dass er um 11:01 vermutlich abgebrochen wurde",v,HIN.test(v))}
`);
