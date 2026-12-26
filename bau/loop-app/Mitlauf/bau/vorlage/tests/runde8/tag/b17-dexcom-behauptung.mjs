import { beweis } from './lauf.mjs';
await beweis('Sensor liefert nichts: Die Mitteilung behauptet, der Zucker stehe in der Dexcom-App', `
lage("alt");k("raus");k("sperren");const m=T.querySelector(".mitteilung").innerText.replace(/\\s+/g," ");k("rein");k("fingertest");tipp("63");k("fingerok");mahl("45","4");const v=blattText().match(/Zeigt auch die Dexcom-App keine Werte, miss am Finger nach\\./);
pruefe("Dieselbe Lage im Vergleich: "+(v?v[0]:"–"),"in der Mitteilung derselbe Vorbehalt, zum Beispiel: Hat auch die Dexcom-App keinen Wert, miss am Finger",m,!/Deinen Zucker siehst du in der Dexcom-App/.test(m));`);
