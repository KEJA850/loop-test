import { beweis } from './gemein.mjs';
await beweis('Die Rückfrage verlangt „Abbruch berichtigen“ oder „Vorzeitig abgebrochen“, der Eintrag danach sagt „nichts mehr zu tun“', `
const abbr=(std,h,mi,m)=>{leer();mahl("60","6",um(10,41),{verz:["3",std]});fertig();const id=neuest().id;oeffne(id);k("abbruch");k("zeit","abbruch");uhrStellen(um(h,mi));k("zeitok");tipp(m);k("abbruchok");return id};
const ver=(was,id,t)=>{oeffne(id);k("aendern");zeitSetzen(t);k("fragen");const f=fr();k("ja");oeffne(id);const e=bl();pruefe(was,"verlangt die Frage etwas, steht es auch im Eintrag",f+"  >>> "+e,!/Tipp danach auf „Abbruch berichtigen“/.test(f)||!/nichts mehr zu tun/.test(e));return D().eintraege.at(-1).verzoegert};
const v=ver("Beginn von 10:41 auf 09:41: Abbruch um 11:21 liegt hinter dem geplanten Ende",abbr("1",11,21,"5"),um(9,41));
pruefe("Datei","kein Abbruch nach dem geplanten Ende ohne offenen Punkt","dauer_h "+v.dauer_h+", geplant "+v.geplant.dauer_h,v.dauer_h<=v.geplant.dauer_h+.02||/Noch offen/.test(bl()));
ver("Beginn von 10:41 auf 10:11: 4 IE passen nicht mehr zu 11:21",abbr("2",11,21,"4"),um(10,11));
leer();mahl("30","3",um(11,41),{verz:["2","2"]});fertig();const a=neuest().id,f=mahl("20","2",um(11,41),{verz:["1","1"]});fertig();oeffne(a);const e=bl();pruefe("Zwei verzögerte Boli in derselben Minute","verlangt die Frage den Abbruch, steht er auch im Eintrag",f+"  >>> "+e,!/verzögerter Bolus von 11:41 abgebrochen/.test(f)||/Noch offen/.test(e));
`);
