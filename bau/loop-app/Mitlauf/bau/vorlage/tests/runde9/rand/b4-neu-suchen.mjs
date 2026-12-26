// „Neu suchen“, wenn schon ein Sensor da war: Vorlage und Plan (T21) widersprechen sich
import { beweis } from './lauf.mjs';
await beweis('Sensor liefert seit 23 Minuten nichts, sie tippt „Neu suchen“ (T21: altes Objekt zuerst ganz verwerfen, Suche läuft weiter, solange steht auf Heute „Sensor wird gesucht“)', `
lage("alt");k("tab","einstellungen");k("verbinden");k("suchen");k("raus");k("rein");
pruefe("Suche läuft noch","true",W.suche,W.suche===true);
const h=txt();pruefe("Heute während der Suche","Sensor wird gesucht",h.match(/Sensor wird gesucht|Letzter Wert.*?Dexcom-App\\./)?.[0],/Sensor wird gesucht/.test(h));
k("tab","einstellungen");const e=txt().match(/Dexcom G7 (.*?) Deine Werte/)[1];pruefe("Einstellungen, Zeile Dexcom G7 während der Suche","wird gesucht",e,/gesucht|Suche/.test(e));
// Abbrechen nach „Neu suchen“ bei einem Sensor, der liefert
lage("normal");k("tab","einstellungen");k("verbinden");k("suchen");k("fertig");
pruefe("Nach „Neu suchen“ und „Schließen“","wird gesucht",txt().match(/Dexcom G7 (.*?) Deine Werte/)[1],/Wird gesucht/.test(txt()));await w(1700);pruefe("Danach von selbst","Verbunden",txt().match(/Dexcom G7 (.*?) Deine Werte/)[1],/Verbunden/.test(txt()));
`);
