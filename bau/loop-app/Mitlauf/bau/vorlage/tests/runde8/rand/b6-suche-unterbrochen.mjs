import { beweis } from './lauf.mjs';
await beweis('Sensor-Suche dauert bis zu 15 Minuten. Sperrt sich das iPhone dabei, steht danach „Noch kein Sensor verbunden“', `
document.querySelector('#sprung [data-i="'+SPRUNG.findIndex(x=>x[0]==="Erster Start")+'"]').click();
W.werte=Object.fromEntries(Object.entries(WDEF).map(([n,d])=>[n,d.stand.map(x=>[...x])]));S=start({blatt:"einrichten",schritt:4,insulin:"Fiasp"});zeichne();
k("schritt");const vorher=blattText();await w(300);k("raus");k("sperren");await w(200);k("rein");const direkt=txt().slice(48,260);await w(2000);const spaeter=txt().slice(48,260);
sag("vor dem Sperren:",vorher.slice(0,150));
pruefe("Schritt 4, „Verbinden“ getippt, nach kurzer Zeit gesperrt und wieder geöffnet","Die Suche läuft weiter oder Heute sagt „Sensor wird gesucht“",direkt,/gesucht|Suche/.test(direkt));
pruefe("Danach gewartet, bis die Suche fertig wäre (Lage normal, der Sensor ist da)","Zucker ist zu sehen",spaeter+" | W.sensor="+W.sensor,W.sensor===true);`);
