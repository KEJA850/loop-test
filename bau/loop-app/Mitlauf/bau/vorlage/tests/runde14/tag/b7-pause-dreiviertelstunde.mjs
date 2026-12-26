import { beweis } from './gemein.mjs';
await beweis('Frühere Pause von 45 Minuten: Die App verlangt „Weniger Basal“ mit der richtigen Dauer, nimmt sie aber nicht an', `
globalThis.MIT_PROZENT=1;const unten=()=>T.querySelector(".aktion").innerText.replace(/\\s+/g," ");
leer();k("eintragen");k("art","Pumpe");k("pumpe","Mehr");tipp("20");k("feld","dauer");tipp("1");zeitSetzen(um(11,1));k("fragen");k("ja");
k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");zeitSetzen(um(9,1));const a=unten();k("pumpe","Weniger");tipp("100");k("feld","dauer");tipp("0,75");const b=unten();
pruefe("Pause 09:01 bis 09:46 nachtragen","geht, oder es steht da, wie",a+" >>> "+b,!q("fragen").disabled||/Vorzeitig beendet/.test(b));
`);
