import { beweis } from './lauf.mjs';
await beweis('Pause ohne laufenden verzögerten Bolus: Rückfrage behauptet, sie breche einen ab', `

lage("normal");verz("50","6","3","6",120);k("fertig");verz("30","4","2","0,5",60);k("fertig");const f=glatt(pause(0));
pruefe("10:41 über 6 h, um 11:41 vom zweiten abgebrochen, der endete um 12:11. Pause um 12:41","kein Satz, dass die Pause einen Bolus abbricht",f,!/Damit ist auch dein verzögerter Bolus abgebrochen/.test(f));
`);
