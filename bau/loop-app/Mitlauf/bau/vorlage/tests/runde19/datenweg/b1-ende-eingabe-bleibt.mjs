// „Mehr“ um 11:02 selbst beendet und gleich eingetragen. Später eine Pause nachgetragen, die im 5-Minuten-Raster 1 bis 4 Minuten davor beginnt (erlaubt seit Runde 16).
// T10: „Hat sie das Ende der alten vorher selbst eingetragen, bleibt diese Zeit stehen.“ Was steht in der Datei? node b1-ende-eingabe-bleibt.mjs [vorlage.html]
import { beweis } from '../tag/gemein.mjs';
await beweis('Wann hat sie das Ende von „Mehr“ eingetragen?', String.raw`
 const z=s=>s&&s.slice(11,16);
 // So stand es um 11:02, nachdem sie „Vorzeitig beendet“ mit „Jetzt“ bestätigt hat (die Uhr der Vorlage steht fest, darum als fertiger Eintrag)
 const lauf=(pause)=>{leer();W.eintraege=[{id:60,typ:"Pumpe",art:"Mehr",prozent:50,text:"50 % mehr",zeit:um(9),eingabe:um(9),geplant:um(13),bis:um(11,2),endeEingabe:um(11,2)}];nr=60;const f=pausiert(pause);return [D().pumpe.find(p=>p.art==="mehr"),f]};
 for(const [n,t,ende] of [["10:58, vier Minuten davor",um(10,58),"10:58"],["11:01, eine Minute davor",um(11,1),"11:01"],["11:02, dieselbe Minute",um(11,2),"11:02"],["11:06, danach",um(11,6),"11:02"]]){const [m,f]=lauf(t);
  pruefe("Pause ab "+n+", eingetragen um 12:41","ende "+ende+", ende_eingabe bleibt 11:02",f+" => ende "+z(m.ende)+", ende_eingabe "+z(m.ende_eingabe)+", geplant "+z(m.geplant),z(m.ende)===ende&&z(m.ende_eingabe)==="11:02")}
 // Gegenstück: Hat sie kein Ende eingetragen, zählt weiter, wann sie die neue Umstellung eingetragen hat
 leer();W.eintraege=[{id:60,typ:"Pumpe",art:"Mehr",prozent:50,text:"50 % mehr",zeit:um(9),eingabe:um(9),geplant:um(13),bis:um(13)}];nr=60;pausiert(um(11,1));const m=D().pumpe.find(p=>p.art==="mehr");
 pruefe("„Mehr“ läuft noch, Pause ab 11:01 löst es ab","ende 11:01, ende_eingabe 12:41","ende "+z(m.ende)+", ende_eingabe "+z(m.ende_eingabe),z(m.ende)==="11:01"&&z(m.ende_eingabe)==="12:41");
`);
