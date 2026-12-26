import { beweis } from '../../beweise/lauf.mjs';
await beweis('Essen eingetragen, Bolus vergessen: Kommt die Dosis mehr als 60 Minuten später als „Mahlzeit“ dazu, zählt dasselbe Essen doppelt, und die Rückfrage sagt nichts', `
const weg=vor=>{lage("normal");W.eintraege=[];S=start();zeichne();k("eintragen");k("art","Nur Essen");tipp("60");k("zeit","eintrag");for(let i=0;i<vor/5;i++)k("vor","+5");k("zeitok");k("fragen");
 k("eintragen");tipp("60");k("feld","dosis");tipp("6");k("fragen");const t=T.querySelector(".frage").innerText.replace(/\\s+/g," ");k("ja");const d=datenDatei().eintraege;return [t,d.reduce((s,e)=>s+(e.gramm||0),0)]};
{const [t,g]=weg(60);pruefe("Gegenprobe: 60 g um 11:41 ohne Insulin, jetzt Mahlzeit 60 g mit 6 IE","fragt „War es dasselbe Essen?“",t,/War es dasselbe Essen/.test(t))}
for(const vor of [65,100,150]){const [t,g]=weg(vor);pruefe("60 g um "+uhr(JETZT-vor)+" ohne Insulin, jetzt (12:41) Mahlzeit 60 g mit 6 IE","fragt „War es dasselbe Essen?“ und rät zu „Korrektur“",t+" | in der Datei "+g+" g",/War es dasselbe Essen/.test(t)&&/Korrektur/.test(t))}`);
