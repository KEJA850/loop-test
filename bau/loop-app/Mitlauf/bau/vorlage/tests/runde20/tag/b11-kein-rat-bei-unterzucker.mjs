import { beweis } from '../../beweise/lauf.mjs';
await beweis('Traubenzucker gegen Unterzucker, dann „Eintrag ändern“: Es darf kein Satz über Insulin dazu dastehen', `
lage("normal");k("eintragen");k("art","Nur Essen");tipp("15");k("hypo");k("fragen");const e=W.eintraege[0];k("tab","verlauf");k("oeffne",e.id);k("aendern");
pruefe("Ändern, gegen Unterzucker="+!!e.hypo,"kein „Kam dazu später Insulin?“",T.querySelector(".blatt").innerText.replace(/\\s+/g," ").slice(0,300),e.hypo&&!/Kam dazu/.test(T.querySelector(".blatt").innerText));
k("abbrechen");k("tab","verlauf");k("oeffne",e.id);k("loeschen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");pruefe("Löschen","kein Satz über Insulin",f,!/Insulin/.test(f));`);
