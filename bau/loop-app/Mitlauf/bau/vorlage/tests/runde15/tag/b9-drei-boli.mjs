// Verschiebt oder löscht sie einen verzögerten Bolus, der einen dritten abgebrochen hatte, nennt die Rückfrage auch den dritten
import { beweis } from './gemein.mjs';
await beweis('Die Rückfrage nennt auch den dritten Eintrag', `
globalThis.MIT_PROZENT=1;const v=(t,h)=>{mahl("60","6",t,{verz:["3",h]});fertig();return neuest().id},les=id=>{oeffne(id);return bl()};
const null100=t=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("0,5");zeitSetzen(t);k("fragen");k("ja")};
leer();const a=v(um(11,8),"1"),b=v(um(11,39),"2");null100(um(11,51));const vor=les(a);oeffne(b);k("aendern");zeitSetzen(um(7,36));k("fragen");let f=fr();k("ja");const nach=les(a);
pruefe("Bolus 11:39 auf 07:36 verschoben, der von 11:08 war dadurch abgebrochen","Die Rückfrage nennt 11:08 und was dort danach steht",f+" >>> davor: "+vor+" >>> danach: "+nach,/Noch offen/.test(vor)&&!/Noch offen/.test(nach)&&/Eintrag von 11:08.*Um 11:51 steht deine Basalrate auf 0/.test(f));
leer();const c=v(um(11,8),"1"),d=v(um(11,39),"2");oeffne(d);k("loeschen");f=fr();k("ja");pruefe("Bolus 11:39 gelöscht","nennt 11:08, dort fällt der Hinweis weg",f+" >>> "+les(c),/Eintrag von 11:08 \\(6,0.IE\\) fällt der Hinweis damit weg/.test(f)&&!/Noch offen/.test(les(c)));
leer();mahl("45","4",um(11,8));fertig();pausiert(um(11,0));f=wieder(um(11,6));pruefe("„Läuft wieder“ vor der Dosis von 11:08","nennt sie als geklärt",f,/Eintrag von 11:08.*fällt der Hinweis damit weg/.test(f));
lage("alt");W.eintraege=[];S=start();zeichne();TU.fingertest();zeichne();tipp("180");k("fingerok");mahl("45","4",null);fertig();const da=neuest();oeffne(W.eintraege.find(e=>e.typ==="Zucker").id);k("loeschen");f=fr();pruefe("Fingertest gelöscht, die Dosis danach hing daran","nennt sie mit Uhrzeit",f+" | Vergleich "+da.loop,da.loop!=null&&/Für die Dosis von 12:41 gibt es dann keinen Vergleich mehr/.test(f));
`);
