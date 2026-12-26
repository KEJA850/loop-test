// Zufällige Tipps, Texte, Minuten und Zuckerwerte. Nach jedem Schritt muss dastehen, was ein ganz neu gemaltes Bild zeigen würde. node a3-wie-ganz-neu.mjs [vorlage] [Startzahl] [Schritte]
import { readFileSync } from 'node:fs'; import { beweis } from './gemein.mjs';
await beweis('Wie ganz neu gemalt', readFileSync(new URL('../../beweise/wie-neu.js', import.meta.url), 'utf8') + `
if(typeof zeichneBald==="undefined"){globalThis.zeichneBald=()=>zeichne()}
const zuf=saatkorn(${+process.argv[3] || 5}),wahl=l=>l[Math.floor(zuf()*l.length)],rot={};let n=0,gleich=0;
for(let i=0;i<${+process.argv[4] || 900};i++){if(i%150===0){lage(wahl(["normal","alt","tief","sommer","keinsensor","ablauf","rechnet","abgleich"]));S=start();zeichne()}
 const z=zuf();let was="Tipp",b0=T.querySelector(".blatt"),s0=T.querySelector(".inhalt");
 if(z<.12){was="Minute";uhrGeht(JETZT+1);zeichneBald()}else if(z<.2){was="Zucker";W.zucker=zuf()<.3?null:{zustand:"wert",wert:60+Math.floor(zuf()*200),pfeil:"→",wort:"stabil",zeit:JETZT-1};zeichneBald()}else if(z<.24){was="Meldung";sagen(wahl(["Kurz.","Noch etwas."]));zeichne()}else if(z<.27){was="warten";SENDET={lange:true};zeichne();const u=wieNeu();if(u)rot[was]||=u;SENDET=null;zeichne()}else if(z<.36&&T.querySelector("[data-eingabe]")&&!S.frage){was="Text";const f=T.querySelector("[data-eingabe]");f.value=wahl(["","abc","Müsli & <b>","x\\ny"]).replace(f.tagName==="INPUT"?/\\n/g:/$^/,"");f.dispatchEvent(new Event("input",{bubbles:true}))}
 else{const l=[...T.querySelectorAll("[data-tu]")].filter(b=>!b.disabled&&!b.closest("[inert]")&&!["bildwahl","raus","design","modus","bildweg","suchen","vorbereiten"].includes(b.dataset.tu));const g=[...new Set(l.map(b=>b.dataset.tu))],tu=wahl(g),b=wahl(l.filter(b=>b.dataset.tu===tu));was="Tipp "+tu+" bei "+(S.blatt||S.ansicht);sperrBis=0;b.click()}
 n++;gleich+=b0&&T.querySelector(".blatt")===b0||s0&&T.querySelector(".inhalt")===s0?1:0;const u=wieNeu();if(u)rot[was]||=u}
const l=Object.entries(rot);pruefe(n+" Schritte","immer wie ganz neu gemalt",l.slice(0,4).map(([a,b])=>a+": "+b).join("\\n              ")||"immer gleich",!l.length);pruefe("dabei etwas stehen gelassen","in den meisten Schritten",gleich+" von "+n,gleich>n*.6);
`);
