import { beweis } from '../../beweise/lauf.mjs';
await beweis('Zu einem „Nur Essen“ kam später doch Insulin: „Eintrag ändern“ zeigt „Mahlzeit“ grau, ohne Grund und ohne den richtigen Weg („Korrektur“)', `
lage("normal");k("eintragen");k("art","Nur Essen");tipp("60");k("zeit","eintrag");k("vor","+60");k("zeitok");k("fragen");const id=W.eintraege[0].id;
k("tab","verlauf");k("oeffne",id);const ein=T.querySelector(".rumpf").innerText.replace(/\\s+/g," ");k("aendern");const grau=[...T.querySelectorAll('.blatt .wahl [data-tu="art"]')].filter(b=>b.disabled).map(b=>b.innerText).join(", "),b=T.querySelector(".blatt").innerText.replace(/\\s+/g," ").replace("Mahlzeit Korrektur Nur Essen Pumpe","");
pruefe("Eintrag: „"+ein+"“. Eintrag ändern, grau sind: "+grau,"ein Satz, dass die Dosis als „Korrektur“ dazukommt",b,/Korrektur/.test(b)||!/Mahlzeit/.test(grau));
k("abbrechen");k("tab","verlauf");k("oeffne",id);k("loeschen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");pruefe("Der zweite Versuch, löschen und neu eintragen","nennt „Korrektur“ oder erlaubt das Neueintragen",f,/Korrektur|neu ein/.test(f));`);
