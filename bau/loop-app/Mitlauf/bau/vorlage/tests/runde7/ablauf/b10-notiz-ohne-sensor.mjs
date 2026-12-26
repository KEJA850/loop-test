import { beweis } from './lauf.mjs';
await beweis('Notiz mit früherer Uhrzeit bekommt einen Zuckerwert, obwohl es keinen Sensor gibt', `
const notiz=()=>{k("notiz");S.notiztext="Test";zeichne();k("zeit","eintrag");k("vor","30");k("zeitok");k("notizok");return W.notizen.at(-1).zucker};
lage("keinsensor");const z1=notiz();pruefe("Noch kein Sensor, Notiz, aufgefallen vor 30 Min. Sensorwerte in der Datendatei: "+datenDatei().zucker.length,"kein Wert",z1,z1==="kein Wert");
lage("tief");k("notiz");S.notiztext="Test";zeichne();k("zeit","eintrag");k("vor","+5");k("zeitok");k("notizok");const z2=W.notizen.at(-1).zucker;pruefe("Sensor zeigt TIEF, Notiz von vor 5 Min.","TIEF (die Datei nennt den Wert auch 'tief')",z2,/TIEF|unter/i.test(z2)||!/2,2/.test(z2));`);
