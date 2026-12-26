import { beweis } from '../../beweise/lauf.mjs';
await beweis('Bluetooth aus: Text tut so, als waere nur diese App betroffen', `
lage("bluetooth");const h=T.querySelector(".wichtig").innerText.replace(/\\s+/g," "),z1=T.querySelector(".zucker small").innerText.replace(/\\s+/g," ");
pruefe("Hinweis auf Heute","sagt, dass auch die Dexcom-App keine Werte und keine Alarme bekommt",h,/Dexcom/.test(h)&&/Alarm/.test(h));
pruefe("Zeile unter dem Zucker","schickt bei Bluetooth aus nicht in die Dexcom-App",z1,!/Schau in die Dexcom-App/.test(z1));
k("raus");k("sperren");const m=T.querySelector(".mitteilung").innerText.replace(/\\s+/g," ");
pruefe("Mitteilung auf dem Sperrbildschirm","warnt vor fehlenden Alarmen statt nur Pumpe ist nicht betroffen",m,/Alarm/.test(m));
lage("bluetooth");k("tab","einstellungen");k("meldungen");const t=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");
pruefe("Seite Meldungen","nennt die Ausnahme Bluetooth aus: dann kommt auch kein Dexcom-Alarm",t.slice(t.indexOf("Bluetooth")),/ohne Bluetooth|Bluetooth aus.*(kein|auch).*Dexcom|Dexcom.*Bluetooth/i.test(t));`);
