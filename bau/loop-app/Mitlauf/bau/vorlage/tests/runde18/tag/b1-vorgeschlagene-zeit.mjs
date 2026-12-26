// Neue Basalrate um 11:01, während „Weniger“ oder eine Pause läuft: Die App sagt selbst „Seit 11:01 …“ und schickt zum Knopf. Dort steht aber „Jetzt“, und niemand fragt nach. Beim Podwechsel macht sie es richtig
import { beweis } from './gemein.mjs';
await beweis('Rat nennt 11:01, das Blatt schlägt 12:41 vor', `
globalThis.MIT_PROZENT=1;
const basal=(w,t)=>{S=start({ansicht:"einstellungen"});zeichne();k("werteblatt");k("wert","Basalrate");k("feld","1");tipp(w);k("zeit","wert");uhrStellen(t);k("zeitok");k("wertspeichern");const f=fr();k("ja");return f};
const LAUF={"Pause ab 10:31":()=>pausiert(um(10,31)),"Weniger 30 % ab 10:31 für 4 h":()=>weniger("30","4",um(10,31))},TUT={"Notiz Pod gewechselt um 11:01":()=>podNotiz(um(11,1)),"neue Basalrate seit 11:01":()=>basal("0,9",um(11,1))};
for(const [was,los] of Object.entries(LAUF))for(const [wo,tu] of Object.entries(TUT)){lage("normal");leer();los();tu();const id=W.eintraege[0].id;oeffne(id);const satz=bl();S=start();zeichne();k("laeuft");const vor=uhr(JETZT-S.vor);k("zeitok");const f=fr();const fragt=/11:01/.test(f);k("ja");oeffne(id);const danach=bl(),p=D().pumpe[0];
 pruefe(was+", dann "+wo,"Satz im Eintrag nennt 11:01. Vorgeschlagen wird 11:01, oder die Rückfrage nennt 11:01","vorgeschlagen "+vor+", Rückfrage: "+f+" || in der Datei: Ende "+p.ende.slice(11,16)+" || Hinweis danach noch da: "+/(Seit|Um) 11:01/.test(danach),/11:01/.test(satz)&&(vor==="11:01"||fragt))}
`);
