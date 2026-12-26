import { beweis } from './lauf.mjs';
await beweis('tag-8: Dem neuen Rat bis zum Ende gefolgt', `
const zeigen=()=>datenDatei().pumpe.filter(p=>!p.geloescht).map(p=>p.art+" "+p.beginn.slice(11,16)+"-"+(p.ende?p.ende.slice(11,16):"offen")).sort().join(" | ");
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",220);pumpe("Weniger",100,"0,4","1");const f=pumpe("Mehr",160,"1,4","0,5");
pruefe("Rückfrage bei „Mehr“ von 10:01","rät zu „Weniger Basal“ um 100 % (0 IE/h), nicht zu „Läuft wieder“",f,/Weniger Basal“ um 100.% \\(0.IE\\/h\\)/.test(f)&&!/Läuft wieder/.test(f));
const p=W.eintraege.find(e=>e.art==="Pausiert");k("tab","verlauf");k("oeffne",p.id);k("loeschen");k("ja");k("tab","heute");pumpe("Weniger",220,"0","0,5");
pruefe("Pause gelöscht und als „Weniger Basal“ 0 IE/h für 0,5 h eingetragen","drei getrennte Zeiten",zeigen(),zeigen()==="mehr 10:01-10:31 | weniger 09:01-09:31 | weniger 11:01-12:01");
`);
