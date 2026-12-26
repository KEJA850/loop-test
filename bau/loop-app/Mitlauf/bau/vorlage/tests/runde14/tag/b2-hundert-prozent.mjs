import { beweis } from './gemein.mjs';
await beweis('Frühere Pause als „100 % weniger“, so wie die App es verlangt: Die Pumpendosis darin wird nicht mehr erwähnt', `
globalThis.MIT_PROZENT=1;
const basal=(art,p,d,t)=>{S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe",art);tipp(p);k("feld","dauer");tipp(d);zeitSetzen(t);k("fragen");const f=fr();k("ja");return f};
leer();mahl("45","4",um(9,41));fertig();const id=neuest().id;basal("Mehr","20","1",um(11,1));
S=start();zeichne();k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");zeitSetzen(um(9,31));const sperre=T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
pruefe("Pod-Ausfall 09:31 bis 10:31 nachtragen","die App schickt zu „Weniger Basal“ um 100 %",sperre,/Eine frühere Pause trägst du als „Weniger Basal“ um 100/.test(sperre));
const f=basal("Weniger","100","1",um(9,31));pruefe("Rückfrage dazu","nennt die Pumpendosis von 09:41, wie bei „Pausiert“",f,/09:41/.test(f));
oeffne(id);const e=bl();pruefe("Eintrag von 09:41 danach","nicht „nichts mehr zu tun“, denn kam die Dosis nie an, muss sie weg",e,!/nichts mehr zu tun/.test(e));
// Gegenprobe mit „Pausiert“
leer();mahl("45","4",um(9,41));fertig();const g=pausiert(um(9,31));pruefe("Gegenprobe: dieselbe Pause als „Pausiert“","nennt die Dosis von 09:41",g,/09:41 hast du 4,0.IE/.test(g));
`);
