import { beweis } from './lauf.mjs';
await beweis('Die Rückfrage verlangt noch einen Schritt, der nächste Bildschirm sagt „In dieser App ist nichts mehr zu tun“', `
const satz=t=>(t.match(/In dieser App ist nichts mehr zu tun\\./)||["steht nicht da"])[0];
lage("normal");pause(30);let f=glatt(verz("40","4","3","2",60)),t=blattText();
pruefe("Erst Pause ab 12:11, dann verzögerter Bolus 11:41. Rückfrage: "+f.match(/Um 12:11.*?abgebrochen“\\./)[0],"der nächste Bildschirm widerspricht nicht",satz(t),!/nichts mehr zu tun/.test(t));k("fertig");
const id=W.eintraege.find(e=>e.verz&&e.id>10).id;k("oeffne",id);t=blattText();pruefe("Sie folgt dem Rat und öffnet den Eintrag, der Knopf „Vorzeitig abgebrochen“ steht darunter","der Eintrag sagt, dass noch etwas fehlt",satz(t),!/nichts mehr zu tun/.test(t));
lage("normal");verz("40","4","3","2",60);k("fertig");f=glatt(pause(30));k("oeffne",W.eintraege.find(e=>e.verz&&e.id>10).id);t=blattText();pruefe("Erst Bolus, dann Pause: "+f.match(/Damit ist.*?abgebrochen“\\./)[0]+" Eintrag geöffnet","der Eintrag sagt, dass noch etwas fehlt",satz(t),!/nichts mehr zu tun/.test(t));
k("abbrechen");const h=txt();pruefe("Nur zur Info, Seite Heute danach","–","Wirkt noch zählt "+h.match(/Wirkt noch ([\\d,]+ IE)/)[1]+", also die vollen 4,0 IE, kein Hinweis auf den offenen Schritt",true);`);
