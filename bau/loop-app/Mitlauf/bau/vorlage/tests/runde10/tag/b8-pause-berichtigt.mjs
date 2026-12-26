import { beweis } from './lauf.mjs';
await beweis('Pause mit falscher Zeit berichtigt: Der Abbruch des verzögerten Bolus bleibt auf der falschen Zeit, ohne Hinweis', `
lage("normal");verz("50","6","3","2",60);k("fertig");const id=W.eintraege[0].id;pause();k("oeffne",id);k("abbruch");const vorschlag=uhr(JETZT-S.abVor);tipp("3,75");k("abbruchok");
k("oeffne",W.eintraege.find(e=>e.typ==="Pumpe").id);const rat=blattText().match(/Vertippt.*?ein\\./)[0];k("loeschen");const l=glatt(S.frage.text);k("ja");const f=glatt(pause(30));k("oeffne",id);const b=blattText();
pruefe("Pause auf 12:41 notiert, Abbruch-Blatt schlug "+vorschlag+" vor. Pause gelöscht und neu ab 12:11. Abbruch in der Datei: "+E(id).verzoegert.abgebrochen.slice(11,16),"ein Hinweis beim Löschen, in der Rückfrage oder im Eintrag, dass der Abbruch jetzt nicht mehr passt","Löschen: "+l+" // Rückfrage: "+f+" // Eintrag: "+b.slice(60,330),/Abbruch|abgebrochen/.test(l+f)||!/nichts mehr zu tun/.test(b));`);
