// tag-1 als Zufallsprobe: Egal wie sie hin und her wechselt und die Zeit ändert, Dosiszeit und Abbruchzeit bleiben stehen
import { beweis } from './gemein.mjs';
await beweis('Eintrag ändern: Art und Zeit wild gewechselt', `
let x=99;const z01=()=>{x^=x<<13;x>>>=0;x^=x>>>17;x^=x<<5;x>>>=0;return x/4294967296},w1=a=>a[Math.floor(z01()*a.length)];const bad=[];let n=0;
for(let i=0;i<500;i++){leer();const ab=i%2===0;W.eintraege=[{id:50,note:null,loop:null,pen:false,eingabe:JETZT,grund:"verz",zeit:um(9,0),typ:"Mahlzeit",g:60,du:4,hypo:false,tempo:"normal",essvor:w1([0,0,-30,20,45]),...(ab?{verz:true,spaeter:1,std:1.5,geplant:[6,3,3],abbruch:true}:{})}];
S=start();TU.oeffne("50");TU.aendern();const w=[];let soll=S.vor;
for(let j=0;j<6;j++){if(z01()<.6){const a=w1(["Mahlzeit","Korrektur","Nur Essen"]);if(a===S.art)continue;TU.art(a);w.push(a)}else{TU.zeit("eintrag");const v0=S.vor;TU.vor(w1(["+5","-5","+60"]));TU.zeitok();soll+=S.vor-v0;w.push("Zeit "+(S.vor-v0))}}
if(S.art==="Nur Essen"){TU.art("Mahlzeit");w.push("Mahlzeit")}
if(S.vor!==soll&&S.vor!==0)bad.push("Zeit: "+w.join(" > ")+" "+S.vor+" statt "+soll);
if(falsch(S)||fehlt(S))continue;n++;TU.fragen();TU.ja();if(ab&&abbruchUm(eintrag(50))!==um(10,30))bad.push("Abbruch: "+w.join(" > ")+" "+uhr(abbruchUm(eintrag(50))))}
pruefe("500 Läufe, davon "+n+" gespeichert","keine Zeit verschoben",bad.length+" falsch "+bad.sort((a,b)=>a.length-b.length).slice(0,3).join(" | "),!bad.length&&n>200);`);
