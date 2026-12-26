import { beweis } from './lauf.mjs';
await beweis('Sensorwert unter der Sicherheitsgrenze, aber weder TIEF noch schnell fallend', `
const satz=()=>/keinen laufenden Bolus abbrechen/.test(txt());
lage("normal");W.werte["Sicherheitsgrenze"]=[[0,"126"]];zeichne();k("oeffne",1);
pruefe("Grenze 126, Zucker 122, alter Eintrag offen","kein Verbot, einen Bolus abzubrechen",satz()?"steht da":"steht nicht da",!satz());
lage("normal");k("oeffne",1);pruefe("Zucker über der Grenze","auch hier kein Verbot (seit Runde 8 überall gestrichen)",satz()?"steht da":"steht nicht da",!satz());`);
