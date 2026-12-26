// Die Pumpe zeigt eine Stunde weniger als das iPhone (nach der Zeitumstellung oder auf Reisen) und bleibt so. Die App weiß das.
// Sie schickt für vergessene Zeiten in den Speicher der Pumpe, sagt aber nirgends, dass sie die Uhrzeit vom iPhone meint.
import { beweis } from './gemein.mjs';
await beweis('Uhrzeiten aus dem Speicher der Pumpe, wenn die Pumpe anders geht', `
globalThis.MIT_PROZENT=1;const HIN=/iPhone|Uhr deiner Pumpe|Uhr der Pumpe|Pumpe zeigt|Pumpe geht|andere Zeit/;
leer();W.lage="sommer";zeichne();k("pumpenuhr","nein");k("vor","+60");k("zeitok");if(S.frage)k("ja");
pruefe("Vorbedingung: Die App weiß, dass die Pumpe eine Stunde weniger zeigt","Abstand 0 statt 60",W.pumpenuhr.abstand+", „"+(W.pumpenuhr.gleich?"wie am iPhone":"andere Zeit")+"“",W.pumpenuhr.abstand===IPHPLUS&&!W.pumpenuhr.gleich);
S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("50");k("feld","dauer");tipp("2");k("zeit","eintrag");let texte=[["Beginn der Umstellung",bl()]];uhrStellen(um(9,1));k("zeitok");k("fragen");k("ja");
const id=neuest().id;oeffne(id);k("laeuft",id);texte.push(["„Beendet um“",bl()]);uhrStellen(um(10,11));k("zeitok");const f=fr();texte.push(["Frage „Endete das damals so?“",f]);k("ja");
pruefe("Vorbedingung: Die Frage schickt in den Speicher der Pumpe","Das steht im Speicher deiner Pumpe",f,/Das steht im Speicher deiner Pumpe/.test(f));
S=start();zeichne();k("eintragen");tipp("45");k("feld","dosis");tipp("6");k("verz");tipp("3");k("feld","std");tipp("2");k("zeit","eintrag");texte.push(["„Wann war das?“ zur Dosis",bl()]);uhrStellen(um(10,41));k("zeitok");k("fragen");texte.push(["Frage zur Dosis",fr()]);k("ja");fertig();
oeffne(neuest().id);k("abbruch");texte.push(["„Vorzeitig abgebrochen“",bl()]);k("zeit","abbruch");texte.push(["„Abgebrochen um“",bl()]);
const mit=texte.filter(([,t])=>HIN.test(t)).map(([n])=>n);
pruefe("Sagt eine der "+texte.length+" Stellen, welche Uhr gilt?","mindestens dort, wo sie im Speicher der Pumpe nachsehen soll",(mit.join(", ")||"keine einzige")+" | "+texte.map(([n,t])=>n+": "+t.slice(0,170)).join(" || "),mit.length>0);
// Was in der Datei landet: Sie liest im Speicher 09:11 (Pumpe) für 10:11 (iPhone) ab und wählt 09:11
const p=datenDatei().pumpe.find(x=>x.id===String(id));pruefe("Datei","zur Kenntnis: gespeichert wird immer die Zeit des iPhones",p.beginn+" bis "+p.ende,p.ende.endsWith(ZONE));
`);
