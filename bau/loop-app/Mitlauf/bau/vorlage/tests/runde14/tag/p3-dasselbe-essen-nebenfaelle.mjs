import { beweis } from './gemein.mjs';
await beweis('tag-3 Lösung: Nebenfälle', `
const ne=(g,t,o={})=>{S=start();zeichne();k("eintragen");if(o.dosis){tipp(g);k("feld","dosis");tipp(o.dosis);k("art","Nur Essen")}else{k("art","Nur Essen");tipp(g)}if(t!=null)zeitSetzen(t);k("fragen");return fr()+" >> "+S.meldung};
leer();mahl("45","4",um(12,1));fertig();let f=ne("45",um(12,21));pruefe("gleiche Gramm","Frage",f,/dasselbe Essen/.test(f));k("ja");pruefe("„Nein, anderes Essen“","gespeichert",D().eintraege.length,D().eintraege.length===2);
leer();mahl("45","4",um(12,1));fertig();f=ne("45",um(12,21));k("nein");pruefe("„Zurück“","nichts gespeichert, Eingabe da",D().eintraege.length+" "+S.kh,D().eintraege.length===1&&S.kh==="45");
leer();mahl("45","4",um(12,1));fertig();f=ne("20",um(12,21));pruefe("andere Gramm","keine Frage",f,/keine Frage/.test(f));
leer();mahl("45","4",um(11,1));fertig();f=ne("45",um(12,21));pruefe("80 Minuten auseinander","keine Frage",f,/keine Frage/.test(f));
leer();mahl("45","4",um(12,1));fertig();f=ne("45",um(12,21),{dosis:"4"});pruefe("auch eine Dosis getippt","„Ohne Insulin speichern?“ nennt auch das Essen",f,/Ohne Insulin speichern.*dasselbe Essen/.test(f));
leer();ne("30",um(12,1));f=ne("30",um(12,11));pruefe("zweimal „Nur Essen“","Frage",f,/dasselbe Essen/.test(f));
lage("fehler");f=ne("45",null);pruefe("Lage „Speichern klappt nicht“","„Nicht gespeichert“ kommt weiter",f+" | "+fr(),/Nicht gespeichert/.test(fr()));
`);
