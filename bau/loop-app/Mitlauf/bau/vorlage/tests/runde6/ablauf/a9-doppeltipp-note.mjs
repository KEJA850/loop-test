import { beweis } from './lauf.mjs';
await beweis('Doppeltipp auf eine Bewertung löscht sie wieder', `
lage("normal");dosis("45","4");k("fragen");k("ja");await w(900);
const id=S.id,tipp1=()=>[...T.querySelectorAll('[data-tu=note]')].find(b=>b.dataset.w==="passend").click();tipp1();await w(120);tipp1();
pruefe("'passend' doppelt getippt, 0,12 s Abstand, echte Sperrzeit der App","Bewertung passend bleibt",String(eintrag(id).note)+", unten steht: "+T.querySelector("[data-tu=fertig]").innerText+", in der Datei: "+JSON.stringify(eintrag(id).bewertungen.map(b=>b.note)),eintrag(id).note==="passend");`);
