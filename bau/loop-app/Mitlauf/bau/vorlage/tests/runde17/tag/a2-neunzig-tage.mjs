// 90 Tage Einträge: Jede Rückfrage und jedes Speichern, das die anderen Einträge vergleicht, bleibt unter einer halben Sekunde, auch Zeichnen nach jedem Tippen. Gemessen im Browser auf dem PC, das iPhone kennt niemand
// Vor Runde 17 waren es bei „4 IE und 45 g“ rund 8 Sekunden, bei „Läuft wieder“ 14
import { beweis } from './gemein.mjs';
await beweis('Dauer am Ende des Tests', `
const fuelle=tage=>{lage("normal");leer();let id=1000;const E=[],U=[],N=[];
 for(let d=1;d<=tage;d++){const T0=-1440*d,neu=(m,x)=>E.push({id:++id,zeit:T0+m,eingabe:T0+m,...x});
  for(const [m,g,du] of [[440,45,4],[735,60,5],[960,20,2],[1130,70,6.5],[1290,0,1]])neu(m,{typ:g?"Mahlzeit":"Korrektur",g:g||undefined,du,loop:du-.5,note:"passend",tempo:"normal",essvor:0});
  neu(600,{typ:"Nur Essen",g:15,hypo:true});neu(1000,{typ:"Pumpe",art:"Weniger",prozent:30,text:"30 % weniger",bis:T0+1090});
  if(d%2)neu(1200,{typ:"Mahlzeit",g:62,du:6,loop:null,grund:"verz",verz:true,spaeter:3,std:2});if(d%5===0)neu(1210,{typ:"Pumpe",art:"Pausiert",text:"",bis:T0+1240,endeEingabe:T0+1240});
  if(d%3===0){U.push({id:++id,art:"pod",beginn:T0+800,ende:null,eingabe:T0+800,geloescht:null});N.push({id:++id,text:"",zeit:T0+800,seite:"Heute",zucker:"kein Wert",neu:false,umstand:id-1})}}
 E.push({id:++id,zeit:um(12,1),eingabe:um(12,1),typ:"Mahlzeit",g:60,du:6,loop:null,grund:"verz",verz:true,spaeter:3,std:2,tempo:"normal",essvor:0},{id:++id,zeit:um(12,6),eingabe:um(12,6),typ:"Pumpe",art:"Weniger",prozent:30,text:"30 % weniger",bis:um(14,6)});
 W.eintraege=E.reverse();W.umstaende=U;W.notizen=N;S=start();return E.length};
const letzte=t=>W.eintraege.find(t),WEGE={
 "4 IE und 45 g":[()=>S=start({blatt:"eintragen",kh:"45",dosis:"4,0"}),()=>TU.fragen()],
 "verzögert":[()=>S=start({blatt:"eintragen",kh:"45",dosis:"4,0",verz:true,spaeter:"2",std:"2"}),()=>TU.fragen()],
 "Pausiert":[()=>S=start({blatt:"eintragen",art:"Pumpe",pumpe:"Pausiert",vor:20}),()=>TU.fragen()],
 "Läuft wieder":[()=>{W.eintraege.unshift({id:++nr,typ:"Pumpe",art:"Pausiert",zeit:um(12,21),eingabe:JETZT,text:"",bis:null});TU.laeuft();S.vor=5},()=>TU.zeitok()],
 "Vorzeitig beendet":[()=>{TU.laeuft(String(letzte(e=>e.art==="Weniger").id));S.vor=10},()=>TU.zeitok()],
 "Eintrag ändern":[()=>{TU.oeffne(String(letzte(e=>e.verz).id));TU.aendern();S.vor+=10},()=>TU.fragen()],
 "Eintrag löschen":[()=>TU.oeffne(String(letzte(e=>e.art==="Weniger").id)),()=>TU.loeschen()],
 "neue Basalrate":[()=>{S=start({ansicht:"einstellungen",blatt:"werteblatt"});TU.wert("Basalrate");S.zeilen[1][1]="0,9";S.seit=15},()=>TU.wertspeichern()],
 "anderes Insulin":[()=>{S=start({ansicht:"einstellungen",blatt:"insulinblatt"});TU.insulin("Lyumjev");S.vor=15},()=>TU.zeitok()],
 "Pumpenuhr":[()=>S=start({ansicht:"einstellungen",blatt:"pumpenuhr",zeitVon:"pumpenuhr"}),()=>uhrMerken(60,JETZT-15,"")],
 "Pod gewechselt":[()=>{S=start();TU.notiz();TU.notizart("pod");S.vor=10},()=>TU.notizok()],
 "Notiz löschen":[()=>{S=start();TU.notiz();TU.notizart("pod");S.vor=10;TU.notizok();S=start({ansicht:"daten"});TU.notizoeffne(String(W.notizen.at(-1).id))},()=>TU.notizweg()],
 "Heute zeichnen":[()=>S=start(),()=>telefon(S)],"Eintragen zeichnen":[()=>S=start({blatt:"eintragen",kh:"45",dosis:"4,0"}),()=>telefon(S)],"Eintrag zeichnen":[()=>S=start({ansicht:"heute",blatt:"eintrag",id:letzte(e=>e.verz).id}),()=>telefon(S)],"Daten zeichnen":[()=>S=start({ansicht:"daten"}),()=>telefon(S)]};
const miss=(tage,n)=>{let best=Infinity;for(let i=0;i<4;i++){fuelle(tage);WEGE[n][0]();const t=performance.now();WEGE[n][1]();best=Math.min(best,performance.now()-t)}return best};
for(const n of Object.keys(WEGE)){miss(3,n);const a=miss(30,n),b=miss(90,n);pruefe(n,"mit 90 Tagen unter 500 ms","30 Tage "+Math.round(a)+" ms, 90 Tage "+Math.round(b)+" ms",b<500)}
`);
