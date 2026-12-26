// Pod-Alarm: Sie notiert zuerst die Pause und trägt danach die Dosis von davor nach (oder schiebt ihre Uhrzeit dorthin). Der Satz zum verstopften Pod fehlt dann
import { beweis } from './gemein.mjs';
await beweis('Verstopfter Pod: Hinweis in beiden Reihenfolgen', `
globalThis.MIT_PROZENT=1;const SATZ=/verstopft|vielleicht nicht ganz an|Kam nichts an|kam (es|das Insulin) nie an/i;
const null100=t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("1");zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
for(const [wie,tu] of [["Pausiert ab 12:31",()=>pausiert(um(12,31))],["100 % weniger ab 11:31",()=>null100(um(11,31))]])for(const kor of [0,1]){const t=wie[0]==="P"?um(12,1):um(11,1),was=(kor?"Korrektur":"Mahlzeit")+" 4 IE um "+uhr(t);
 leer();mahl("45","4",t,{kor});fertig();let f=tu();pruefe(was+", dann "+wie,"Satz zum Pod (Gegenprobe, ist schon richtig)",f,SATZ.test(f));
 leer();tu();f=mahl("45","4",t,{kor});const g=bl();fertig();oeffne(W.eintraege.find(e=>e.du).id);const e=bl();pruefe(wie+", dann "+was,"derselbe Satz, in der Frage, danach oder im Eintrag",f+" >>> "+g+" >>> "+e,SATZ.test(f)||SATZ.test(g)||SATZ.test(e))}
// Beim Ändern: Die Uhrzeit der Dosis rutscht erst dadurch in das Fenster
leer();mahl("45","4",um(6,1));fertig();const id=neuest().id;pausiert(um(12,31));oeffne(id);k("aendern");zeitSetzen(um(12,1));k("fragen");let f=fr();pruefe("Dosis von 06:01 auf 12:01 berichtigt, Pause ab 12:31 steht schon","derselbe Satz",f,SATZ.test(f));
// Dosis vom Pen und lange davor: weiter kein Satz
leer();pausiert(um(12,31));f=mahl("45","4",um(12,1),{pen:1});oeffne(W.eintraege.find(e=>e.du).id);pruefe("Pen, zur Kenntnis","im Eintrag kein Satz",bl(),!SATZ.test(bl()));
leer();pausiert(um(12,31));f=mahl("45","4",um(9,1));pruefe("Dosis 3,5 Stunden davor, der Alarm wäre längst gekommen","kein Satz",f,!SATZ.test(f));
`);
