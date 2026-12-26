// Gleicht ein Eintrag erst durch das Ändern einem anderen, kommt dieselbe Nachfrage wie beim neuen Eintrag. Nie gegen sich selbst, und nicht nochmal, wenn er ihm schon vorher glich
import { beweis } from './gemein.mjs';
await beweis('Dasselbe Essen beim Ändern', `
const ne=(g,t,hypo)=>{S=start();zeichne();k("eintragen");k("art","Nur Essen");if(hypo)k("hypo");k("feld","kh");tipp(g);if(t!=null)zeitSetzen(t);k("fragen");if(S.frage)k("ja");return neuest().id};
const ma=(g,d,t)=>{mahl(g,d,t);fertig();return neuest().id};
const aend=(id,tu)=>{oeffne(id);k("aendern");tu();k("fragen");return fr()},g=x=>()=>{k("feld","kh");tipp(x)};
const F=/War es dasselbe Essen\\?/;let id,f;
leer();ma("45","4",um(12,1));id=ne("40",um(12,21));f=aend(id,g("45"));pruefe("„Nur Essen“ 40 auf 45 g, 45 g mit 4 IE stehen schon um 12:01","Nachfrage mit dem Weg",f,/Um 12:01 hast du schon 45.g mit 4,0.IE eingetragen\\. War es dasselbe Essen\\? Dann geh zurück und lösch diesen Eintrag/.test(f));k("ja");pruefe("trotzdem „Speichern“","45 g gespeichert",eintrag(id).g,eintrag(id).g===45);
f=aend(id,()=>{k("essen");k("tempo","langsam");k("essenok")});pruefe("derselbe Eintrag nochmal, nur das Tempo","keine zweite Nachfrage, er glich schon vorher",f,!F.test(f)&&/Essen wirkt langsam/.test(f));
leer();id=ma("45","4",um(12,1));f=aend(id,g("50"));pruefe("einziger Eintrag, 45 auf 50 g","nie gegen sich selbst",f,!F.test(f));f=aend(id,()=>zeitSetzen(um(12,11)));pruefe("einziger Eintrag, nur die Uhrzeit","nie gegen sich selbst",f,!F.test(f));
leer();ma("45","4",um(12,1));id=ma("40","2",um(12,31));f=aend(id,g("45"));pruefe("Mahlzeit gleicht einer anderen Mahlzeit","Weg „Korrektur“, das Insulin bleibt",f,/Um 12:01 hast du schon 45.g mit 4,0.IE eingetragen\\. War es dasselbe Essen\\? Dann geh zurück und tipp oben auf „Korrektur“, dein Insulin bleibt drin/.test(f));
leer();ne("45",um(10,1));id=ma("45","4",um(12,1));f=aend(id,()=>zeitSetzen(um(10,31)));pruefe("Mahlzeit auf die Zeit eines „Nur Essen“ verschoben","Weg: das andere löschen",f,/Um 10:01 hast du schon 45.g ohne Insulin eingetragen\\. War es dasselbe Essen\\? Dann lösch danach den Eintrag von 10:01/.test(f));
leer();ma("45","4",um(12,1));id=ne("40",um(12,21));f=aend(id,g("50"));pruefe("andere Gramm","keine Nachfrage",f,!F.test(f));
leer();ma("45","4",um(10,1));id=ne("40",um(12,21));f=aend(id,g("45"));pruefe("über 60 Minuten auseinander","keine Nachfrage",f,!F.test(f));
leer();ma("15","1",um(12,1));id=ne("10",um(12,21),1);f=aend(id,g("15"));pruefe("Gegen Unterzucker","keine Nachfrage",f,!F.test(f));
leer();ma("45","4",um(12,1));id=ma("40","2",um(12,31));f=aend(id,()=>k("art","Korrektur"));pruefe("auf „Korrektur“ geändert","kein Essen mehr, keine Nachfrage",f,!F.test(f));
leer();ma("45","4",um(12,1));id=ma("40","2",um(12,31));f=aend(id,()=>{k("art","Nur Essen");k("feld","kh");tipp("45")});pruefe("Insulin kam nie an, dabei 45 g","Nachfrage",f,F.test(f)&&/2,0.IE werden aus dem Eintrag entfernt/.test(f));
`);
