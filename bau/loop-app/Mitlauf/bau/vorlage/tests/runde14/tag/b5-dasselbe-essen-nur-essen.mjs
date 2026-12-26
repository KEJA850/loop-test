import { beweis } from './gemein.mjs';
await beweis('Mahlzeit mit Dosis eingetragen, dasselbe Essen danach nochmal als „Nur Essen“: keine Nachfrage, es zählt doppelt', `
leer();mahl("45","4",um(12,1));fertig();k("eintragen");k("art","Nur Essen");tipp("45");zeitSetzen(um(12,21));k("fragen");const f=fr(),m=S.meldung;
pruefe("45 g um 12:21, nach 45 g mit 4 IE um 12:01","Frage: War es dasselbe Essen?",f+" "+m,/dasselbe Essen/.test(f));const g=D().eintraege.reduce((s,e)=>s+(e.gramm||0),0);pruefe("Gramm in der Datei ohne Nachfrage","45",g,/dasselbe Essen/.test(f)||g===45);
leer();k("eintragen");k("art","Nur Essen");tipp("45");zeitSetzen(um(12,1));k("fragen");if(S.frage)k("ja");const h=mahl("45","4",um(12,21));pruefe("Gegenprobe andersherum","die Frage kommt",h,/dasselbe Essen/.test(h));
leer();mahl("15","1",um(12,1));fertig();k("eintragen");k("art","Nur Essen");k("hypo");k("feld","kh");tipp("15");k("fragen");pruefe("Gegen Unterzucker","keine Frage, es muss schnell gehen",fr(),!S.frage);
`);
