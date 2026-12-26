// Gegenprobe zu tag-6: Fehlt beim verzögerten Bolus davor der Abbruch, steht das auch neben Loops Zahl
import { beweis } from './gemein.mjs';
await beweis('Offener Abbruch neben Loops Zahl', `
leer();mahl("60","6",um(9,39),{verz:["3","4"]});fertig();const vid=neuest().id;pausiert(um(10,30));wieder(um(10,50));
let f=mahl("45","4",null),t=bl();const r=T.querySelector(".rumpf");pruefe("Vergleich gleich nach dem Speichern","Noch offen, passt ins Bild",f+" | "+t+" | "+r.scrollHeight+" von "+r.clientHeight,/Noch offen: Beim verzögerten Bolus von 09:39 fehlt der Abbruch/.test(t)&&r.scrollHeight<=r.clientHeight+1);fertig();const id=neuest().id;oeffne(id);
pruefe("im Eintrag","mit Knopfname",bl(),/09:39 fehlt der Abbruch. Tipp in seinem Eintrag auf „Vorzeitig abgebrochen“/.test(bl()));
oeffne(vid);k("abbruch");tipp("4");k("abbruchok");oeffne(id);pruefe("Abbruch eingetragen","nichts mehr offen",bl(),!/Noch offen/.test(bl()));`);
