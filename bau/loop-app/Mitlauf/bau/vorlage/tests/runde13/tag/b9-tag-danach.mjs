import { beweis } from './gemein.mjs';
await beweis('Einen Tag später verlangt „Noch offen“ Löschen und Neueintragen, neu eintragen geht nur 24 Stunden zurück', `
leer();pausiert(um(8,0));wieder(um(9,0));mahl("45","4",um(8,30));fertig();const id=neuest().id,pid=W.eintraege.find(e=>e.typ==="Pumpe").id;tagSpaeter();
oeffne(id);const t=bl();oeffne(pid);const p=bl();k("loeschen");const f=fr();
pruefe("Eintrag von gestern 08:30, 28 Stunden her","Kein Rat, der nicht mehr geht (neuGeht)","Eintrag: "+t+" | Pause: "+p+" | Löschfrage: "+f,!/trag (sie|ihn) .*neu ein/.test(t));`);
