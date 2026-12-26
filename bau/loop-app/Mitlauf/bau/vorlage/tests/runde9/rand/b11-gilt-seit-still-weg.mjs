// Nur „Gilt seit“ berichtigt, dann „Zurück“: Die neue Zeit ist ohne Frage weg. Bei einer getippten Zahl fragt die App
import { beweis } from './lauf.mjs';
await beweis('Basalrate, falsches „Gilt seit“ berichtigen (T12) und mit „Zurück“ verlassen', `
k("tab","einstellungen");k("werteblatt");k("wert","Basalrate");tipp("0,9");k("blattzurueck");
pruefe("Zahl getippt, Zurück","Eingabe verwerfen?",S.frage?.titel||"keine Frage",!!S.frage);
S=start({ansicht:"einstellungen"});zeichne();
k("werteblatt");k("wert","Basalrate");k("zeit","wert");k("vor","+1440");k("zeitok");
pruefe("Zeit steht im Blatt","gestern, 12:41",/gestern, 12:41/.test(txt())?"gestern, 12:41":"-",/gestern, 12:41/.test(txt()));
k("blattzurueck");
pruefe("nur die Zeit gewählt, Zurück","Eingabe verwerfen?",S.frage?.titel||"keine Frage, Zeit ist weg",!!S.frage);
`);
