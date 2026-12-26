// Pod-Fehler 10:01, neuer Pod 10:31, „Läuft wieder“ erst um 12:01 eingetragen. Der Podwechsel als Notiz: einmal davor, einmal am Abend nachgetragen
import { beweis } from './gemein.mjs';
await beweis('Podwechsel nachgetragen, wenn die Umstellung schon ein Ende hat', `
globalThis.MIT_PROZENT=1;
const beende=(id,t)=>{oeffne(id);if(eintrag(id).art==="Pausiert"){S=start();zeichne();k("laeuft")}else k("laeuft",id);uhrStellen(t);k("zeitok");const f=fr();k("ja");return f};
const LOS={"Pause ab 10:01, Ende um 12:01 eingetragen":[()=>pausiert(um(10,1)),id=>beende(id,um(12,1))],"Weniger 30 % ab 10:01, um 12:01 beendet":[()=>weniger("30","4",um(10,1)),id=>beende(id,um(12,1))],"Pause ab 10:01, abgelöst durch Weniger um 12:01":[()=>pausiert(um(10,1)),()=>weniger("30","1",um(12,1))]};
for(const [was,[los,ende2]] of Object.entries(LOS)){
 lage("normal");leer();podNotiz(um(10,31));const a1=los(),id1=W.eintraege[0].id,a2=ende2(id1);
 lage("normal");leer();los();const id=W.eintraege[0].id;ende2(id);const f=podNotiz(um(10,31));oeffne(id);const e=bl();const p=D().pumpe.find(p=>p.id===String(id));
 pruefe(was+", dann Notiz „Pod gewechselt“ um 10:31","irgendwo ein Satz, dass es mit dem neuen Pod um 10:31 schon zu Ende war. Notiz zuerst: "+(a1+" || "+a2).slice(0,600),"Fenster: "+(f||"keines")+" || Eintrag: "+e.slice(0,300)+" || Datei: "+p.beginn.slice(11,16)+" bis "+p.ende.slice(11,16),/10:31/.test(f+e))}
`);
