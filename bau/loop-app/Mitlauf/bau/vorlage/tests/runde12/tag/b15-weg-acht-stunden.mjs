// Führt der Rat aus tag-9 (löschen, neu eintragen) ans Ziel? Und: Dosis mit Vergleich, während die Pause noch läuft
const { beweis } = await import('../tag/lauf.mjs');
await beweis('Rat aus tag-9 bis zum Ende gegangen', `
lage("normal");W.eintraege=[];zeichne();mahl(45,"6",60,{verz:["3","2"]});fertig();k("tab","verlauf");const id=W.eintraege[0].id;k("oeffne",id);k("abbruch");k("zeit","abbruch");zeit(30);k("zeitok");tipp("4");k("abbruchok");
k("oeffne",id);k("loeschen");const lf=frageText();k("ja");
k("tab","heute");mahl(45,"6",900,{verz:["3","2"]});fertig();k("tab","verlauf");const n=W.eintraege.find(e=>e.du);k("oeffne",n.id);k("abbruch");k("zeit","abbruch");zeit(870);k("zeitok");tipp("4");k("abbruchok");
const d=datenDatei().eintraege.find(e=>!e.geloescht&&e.dosis);
pruefe("neuer Eintrag in der Datei","gestern 21:41, Abbruch 22:11, 4 IE",JSON.stringify([d.zeit,d.dosis,d.verzoegert])+" | Löschfrage: "+lf,/22T21:41/.test(d.zeit)&&/22T22:11/.test(d.verzoegert.abgebrochen)&&d.dosis===4);
lage("normal");W.eintraege=[];zeichne();pumpe("Pausiert",60);const f=mahl(45,"4",0);pruefe("Dosis von jetzt mit Vergleich, Pause läuft noch","Bildschirm danach",f.slice(0,200)+" || "+blattText().slice(0,500),true);
`);
