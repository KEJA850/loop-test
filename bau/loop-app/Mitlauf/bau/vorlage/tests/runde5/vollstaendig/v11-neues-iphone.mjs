import { beweis } from './lauf.mjs';
await beweis('Neues iPhone während der 90 Tage: Dazu steht nirgends etwas', `
const t=alleTexte(),re=/(neues|anderes|altes) (iPhone|Handy)|(iPhone|Handy) (wechsel|tausch)/i;
pruefe("Neues iPhone in "+t.length+" Ansichten","irgendwo: vorher Daten senden, Kevin Bescheid geben",t.filter(x=>re.test(x[1])).length+" mal",t.some(x=>re.test(x[1])));`);
