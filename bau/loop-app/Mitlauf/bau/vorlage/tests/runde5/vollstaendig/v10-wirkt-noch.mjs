import { beweis } from './lauf.mjs';
await beweis('Wirkt noch: Zwei zugesagte Erklärungen fehlen', `
lage("normal");k("wirkt");const b=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Warum die Zahl von der Pumpe abweicht","Satz: Loop rechnet fest mit 6 Stunden, an der Pumpe sind 2 bis 6 Stunden eingestellt",b.slice(-150),/6 Stunden|deine Pumpe rechnet|anders als/i.test(b));
pruefe("Wert unter null (nach Pause)","ein Satz dazu","keiner",/unter null|weniger als normal|minus/i.test(b));`);
