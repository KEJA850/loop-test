import { beweis } from './lauf.mjs';
await beweis('„Einen normalen Podwechsel musst du nicht eintragen“: Lief Weniger, Mehr oder ein verzögerter Bolus, bricht der Podwechsel sie ab', `
const lies1=()=>{k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");const t=blattText().match(/Wenn du „Insulinabgabe.*?„Läuft wieder“\\./)[0];k("abbrechen");k("ja");return t};
const gut=t=>/abgebrochen|Vorzeitig/.test(t);
lage("normal");verz("60","6","4","4",60);k("fertig");let t=lies1();pruefe("Verzögerter Bolus läuft (4 IE bis 15:41), sie wechselt den Pod und liest nach","ein Satz, dass er abgebrochen ist und was sie tippen soll",t,gut(t));
lage("normal");basal("Mehr","1,5","3",0);t=lies1();pruefe("Mehr Basal läuft bis 15:41, sie wechselt den Pod und liest nach. Heute zeigt danach: "+txt().match(/Basal 1,50 IE.h .*?notiert/)[0],"ein Satz, dass es beendet ist und was sie tippen soll",t,gut(t));`);
