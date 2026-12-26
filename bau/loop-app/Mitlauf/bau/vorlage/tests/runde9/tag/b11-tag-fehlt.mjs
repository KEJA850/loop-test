import { beweis } from './lauf.mjs';
await beweis('„Überschneidet sich mit …“ nennt bei gestern den Tag nicht', `

lage("normal");const g=basal("Weniger","0,4","1",1260);
pruefe("Beginn gestern, 15:41, Sperre wegen gestern, 16:00","nennt „gestern“",g,/gestern/.test(g));
`);
