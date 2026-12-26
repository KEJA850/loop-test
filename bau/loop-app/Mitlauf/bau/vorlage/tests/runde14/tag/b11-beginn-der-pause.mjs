import { beweis } from './gemein.mjs';
await beweis('Die Pause begann in Wirklichkeit erst nach der Dosis: „Läuft wieder“ und die Rückfrage zur Dosis geben nur dem Ende die Schuld', `
// Dosis 11:36 kam an. Die Pumpe stand 11:46 bis 12:31, als Beginn ist aus Versehen 11:31 notiert
leer();mahl("45","4",um(11,36));fertig();pausiert(um(11,31));const f=wieder(um(12,31));
pruefe("„Läuft wieder“ um 12:31","nennt auch den Fall, dass die Pause später begann",f,/Beginn|noch oder schon wieder|richtigen Zeiten|noch lief|lief sie da noch/.test(f));
// dem Rat folgen
leer();mahl("45","4",um(11,36));fertig();pausiert(um(11,31));wieder(um(11,36));const p=D().pumpe[0],min=(Date.parse(p.ende)-Date.parse(p.beginn))/60000;
pruefe("Wer dem Rat folgt („frühere Zeit wählen“)","die Pause bleibt rund 45 Minuten lang, oder die Frage nennt den Beginn",p.beginn.slice(11,16)+" bis "+p.ende.slice(11,16)+", "+min+" Minuten",/Beginn|lief sie da noch/.test(f)||min>=30);
leer();pausiert(um(11,31));wieder(um(12,31));const g=mahl("45","4",um(11,36));pruefe("Rückfrage zur Dosis, wenn die Pause schon drinsteht","sagt „die Zeiten der Pause“ wie der nächste Bildschirm, nicht nur „das Ende“",g+"  >>> "+bl(),!/stimmt das Ende der Pause nicht/.test(g));
`);
