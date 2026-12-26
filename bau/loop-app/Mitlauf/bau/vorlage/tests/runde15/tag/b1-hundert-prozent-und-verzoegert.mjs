// Frühere Pause als „100 % weniger“ und ein verzögerter Bolus, der hineinläuft. node b1-….mjs [vorlage.html]
import { beweis } from './gemein.mjs';
await beweis('Verzögerter Bolus läuft in eine Pause, die als „100 % weniger“ eingetragen ist', `
globalThis.MIT_PROZENT=1;
const basal=(art,p,d,t)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",art);tipp(p);k("feld","dauer");tipp(d);zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
const HIN=/pausiert.*(Vorzeitig abgebrochen|Abbruch berichtigen)/;
// Der Weg, den die App selbst verlangt: „Mehr“ steht später schon da, die Pause geht nur als 100 % weniger
leer();basal("Mehr","20","1",um(11,41));S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");zeitSetzen(um(10,31));
const sp=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");pruefe("Vorbedingung: Pause ab 10:31 nachtragen","die App schickt zu 100 % weniger",sp,/Weniger Basal“ um 100/.test(sp));
// A: zuerst die Dosis, dann die Pause
leer();basal("Mehr","20","1",um(11,41));mahl("45","6",um(10,1),{verz:["3","2"]});fertig();let id=neuest().id,f=basal("Weniger","100","1",um(10,31));
pruefe("A Dosis zuerst: Rückfrage zu 100 %","nennt den verzögerten Bolus (Gegenprobe, ist schon richtig)",f,/verzögerter Bolus von 10:01 abgebrochen/.test(f));
oeffne(id);let b=bl();pruefe("A danach, Eintrag von 10:01","ein Satz wie bei einer Dosis mitten in 100 %: War die Pumpe pausiert, „Vorzeitig abgebrochen“",b,HIN.test(b.split("Eintrag ändern Eintrag löschen")[0].replace(/ Vorzeitig abgebrochen $/,"")));
// B: zuerst die Pause, dann die Dosis
leer();basal("Mehr","20","1",um(11,41));basal("Weniger","100","1",um(10,31));f=mahl("45","6",um(10,1),{verz:["3","2"]});b=bl();fertig();id=neuest().id;oeffne(id);const e=bl();
pruefe("B Pause zuerst: Rückfrage zur Dosis, nächster Bildschirm oder Eintrag","mindestens einer sagt es",f+" >>> "+b+" >>> "+e,HIN.test(f)||HIN.test(b)||/War die Pumpe/.test(e));
// C: Der Abbruch steht schon drin, aber 40 Minuten zu spät
leer();mahl("45","6",um(10,1),{verz:["3","2"]});fertig();id=neuest().id;oeffne(id);k("abbruch");k("zeit","abbruch");uhrStellen(um(11,11));k("zeitok");tipp("4,5");k("abbruchok");f=basal("Weniger","100","1",um(10,31));oeffne(id);
pruefe("C Abbruch steht um 11:11, dann 100 % ab 10:31","Frage oder Eintrag verweist auf „Abbruch berichtigen“, wie bei „Pausiert“",f+" >>> "+bl(),/„Abbruch berichtigen“/.test(f+bl()));
// Gegenprobe: dieselbe Dosis und eine echte „Pausiert“
leer();mahl("45","6",um(10,1),{verz:["3","2"]});fertig();id=neuest().id;pausiert(um(10,31));wieder(um(11,31));oeffne(id);const g=bl();pruefe("Gegenprobe mit „Pausiert“","Noch offen",g,/Noch offen: Um 10:31 hat die Pause diesen Bolus abgebrochen/.test(g));
// Gegenprobe: normale Dosis mitten in 100 % weniger bekommt den Satz
leer();mahl("45","4",um(10,41));fertig();id=neuest().id;basal("Weniger","100","1",um(10,31));oeffne(id);const h=bl();pruefe("Gegenprobe: normale Dosis um 10:41 in 100 %","Satz im Eintrag",h,/War die Pumpe da pausiert/.test(h));
`);
