import { beweis } from './lauf.mjs';
await beweis('"Dexcom G7 verbunden." obwohl Bluetooth aus ist und kein neuer Wert kommt', `
for(const l of ["bluetooth","alt"]){lage(l);k("tab","einstellungen");k("verbinden");k("suchen");await w(1700);const t=txt(),z=(t.match(/Dexcom G7 (Letzter Wert.*?) Deine Werte/)||[])[1]||"";
pruefe("Lage "+l+": Einstellungen, Dexcom G7, 'Neu suchen'","keine Meldung 'verbunden', solange nichts kommt",(t.match(/Dexcom G7 verbunden\\./)||["(keine Meldung)"])[0]+" Darüber steht weiter: "+z,!/Dexcom G7 verbunden\\./.test(t));}`);
