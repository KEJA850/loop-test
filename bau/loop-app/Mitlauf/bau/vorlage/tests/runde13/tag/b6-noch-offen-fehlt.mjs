import { beweis } from './gemein.mjs';
await beweis('Dosis mit Vergleich in einer Pause: „Noch offen“ fehlt', `
leer();pausiert(um(11,30));let f=mahl("45","4",null),t=bl();fertig();oeffne(neuest().id);
pruefe("Pause läuft laut App, Pumpendosis jetzt","Nach dem Speichern und im Eintrag steht „Noch offen“","Frage: "+f+" | danach: "+t+" | Eintrag: "+bl(),/Noch offen/.test(t)&&/Noch offen/.test(bl()));
leer();pausiert(um(11,30));wieder(null);f=mahl("45","4",um(12,30));t=bl();fertig();oeffne(neuest().id);
pruefe("Pause 11:30 bis 12:41, Pumpendosis 12:30","Nach dem Speichern und im Eintrag steht „Noch offen“","Frage: "+f+" | danach: "+t+" | Eintrag: "+bl(),/Noch offen/.test(t)&&/Noch offen/.test(bl()));`);
