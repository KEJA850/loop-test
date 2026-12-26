import { beweis } from './lauf.mjs';
await beweis('Vertippte Umstellung: Ein Bildschirm sagt „Lösch den Eintrag“, die Frage danach „Nur löschen, wenn es diese Umstellung nicht gab“', `

lage("normal");pause(30);const rat=basal("Weniger","0,4","1",60);k("abbrechen");k("ja");const id=W.eintraege.find(e=>e.art==="Pausiert").id;k("oeffne",id);const b=blattText();k("loeschen");const f=glatt(S.frage.text);
pruefe("Frage nach dem Rat „"+(rat.match(/Lösch zuerst[^.]*/)||[""])[0]+"“ und „"+(b.match(/Vertippt[^.]*/)||[""])[0]+"“","lässt das Löschen zum Neu-Eintragen zu",f,/neu ein|vertippt|falsch|stimmt/i.test(f));
`);
