import { beweis } from '../../beweise/lauf.mjs';
await beweis('Pod fällt von selbst aus: Das Blatt schickt sie zu „Pausiert“, die Rückfrage fragt dann aber, ob sie es an der Pumpe umgestellt hat', `
lage("normal");k("eintragen");k("art","Pumpe");k("pumpe","Pausiert");const b=T.querySelector(".blatt").innerText.replace(/\\s+/g," ");k("fragen");const f=T.querySelector(".frage").innerText.replace(/\\s+/g," ");
pruefe("Blatt: „"+(b.match(/Wenn du „Insulinabgabe[^.]*\\./)||[""])[0]+"“","Frage und Antwort passen auch, wenn sie nichts umgestellt hat",f,!(/kein Insulin mehr abgegeben/.test(b)&&/umgestellt\\?/.test(f)&&/Ja, umgestellt/.test(f)));`);
