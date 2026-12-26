import { beweis } from '../../beweise/lauf.mjs';
await beweis('tag-1: Ränder der Lösung (180 Minuten, andere Gramm, gegen Unterzucker, Mahlzeit mit Insulin, Ändern)', `
const ein=(art,g,ie,vor,hypo)=>{k("eintragen");k("art",art);tipp(String(g));if(ie){k("feld","dosis");tipp(String(ie))}if(hypo)k("hypo");if(vor){k("zeit","eintrag");for(let i=0;i<vor/5;i++)k("vor","+5");k("zeitok")}k("fragen")};
const text=()=>T.querySelector(".frage")?.innerText.replace(/\\s+/g," ")||"-";const leer=()=>{lage("normal");W.eintraege=[];S=start();zeichne()};
const fall=(was,soll,vorher,neu)=>{leer();for(const v of vorher){ein(...v);if(S.frage)k("ja");S=start();zeichne()}ein(...neu);const t=text(),hat=/War es (dasselbe Essen|eines davon)/.test(t);pruefe(was,soll?"fragt":"fragt nicht",t.slice(0,230),hat===soll);return t};
fall("60 g ohne Insulin vor 180 Min.",true,[["Nur Essen",60,0,180]],["Mahlzeit",60,6,0]);
fall("60 g ohne Insulin vor 185 Min.",false,[["Nur Essen",60,0,185]],["Mahlzeit",60,6,0]);
fall("20 g ohne Insulin vor 90 Min., jetzt 60 g",false,[["Nur Essen",20,0,90]],["Mahlzeit",60,6,0]);
fall("60 g gegen Unterzucker vor 90 Min.",false,[["Nur Essen",60,0,90,true]],["Mahlzeit",60,6,0]);
fall("Mahlzeit 60 g mit 6 IE vor 90 Min., nachgespritzt",true,[["Mahlzeit",60,6,90]],["Mahlzeit",60,2,0]);
fall("Mahlzeit 60 g mit 6 IE vor 185 Min.",false,[["Mahlzeit",60,6,185]],["Mahlzeit",60,2,0]);
fall("Mahlzeit 45 g vor 90 Min., jetzt 60 g",false,[["Mahlzeit",45,4,90]],["Mahlzeit",60,6,0]);
{const t=fall("Mahlzeit 60 g vor 150 Min. und „Nur Essen“ 60 g vor 20 Min.",true,[["Mahlzeit",60,6,150],["Nur Essen",60,0,20]],["Mahlzeit",60,6,0]);pruefe("nennt das nähere","60 g ohne Insulin",t.slice(0,230),/60 g ohne Insulin/.test(t))}
fall("Mahlzeit 60 g vor 90 Min., jetzt Nur Essen 60 g",false,[["Mahlzeit",60,6,90]],["Nur Essen",60,0,0]);
fall("Nur Essen 60 g vor 90 Min., jetzt Nur Essen 60 g",false,[["Nur Essen",60,0,90]],["Nur Essen",60,0,0]);
{const t=fall("60 g ohne Insulin vor 150 Min. und Nachtisch 20 g vor 30 Min.",true,[["Nur Essen",60,0,150],["Nur Essen",20,0,30]],["Mahlzeit",60,6,0]);pruefe("nennt die 60 g","60 g ohne Insulin",t.slice(0,230),/60 g ohne Insulin/.test(t))}
`);
